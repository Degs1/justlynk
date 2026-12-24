package httpapi

import (
	"encoding/json"
	"errors"
	"net/http"
	"regexp"
	"strings"
	"time"

	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/config"
	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type AuthHandlers struct {
	cfg      config.Config
	db       *database.MongoDB
	jwtSvc   *auth.JWTService
	verifier auth.OIDCVerifier
}

func NewAuthHandlers(cfg config.Config, db *database.MongoDB, jwtSvc *auth.JWTService, verifier auth.OIDCVerifier) *AuthHandlers {
	return &AuthHandlers{
		cfg:      cfg,
		db:       db,
		jwtSvc:   jwtSvc,
		verifier: verifier,
	}
}

// HandleServerInfo serves GET /api/v1/server/info (public).
func (h *AuthHandlers) HandleServerInfo(w http.ResponseWriter, _ *http.Request) {
	providers := []string{"google"}
	WriteJSON(w, http.StatusOK, map[string]any{
		"name":             h.cfg.ServerName,
		"version":          h.cfg.ServerVersion,
		"deployment":       h.cfg.DeploymentMode,
		"oauth_providers":  providers,
		"google_client_id": h.cfg.GoogleOAuthClientID,
		"endpoints": map[string]string{
			"ws_app":    h.cfg.PublicWSAppURL,
			"mqtt_tls":  h.cfg.PublicMQTTURL,
			"ws_device": h.cfg.PublicWSDeviceURL,
		},
	})
}

type oauthRequest struct {
	Provider   string `json:"provider"`
	IDToken    string `json:"id_token"`
	DeviceInfo string `json:"device_info"`
}

// HandleOAuth serves POST /api/v1/auth/oauth (strictly OAuth-only, zero passwords).
func (h *AuthHandlers) HandleOAuth(w http.ResponseWriter, r *http.Request) {
	var req oauthRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_REQUEST", "Invalid JSON body", nil)
		return
	}
	if req.Provider == "" {
		req.Provider = "google"
	}

	identity, err := h.verifier.Verify(r.Context(), req.Provider, req.IDToken)
	if err != nil {
		WriteError(w, http.StatusUnauthorized, "OAUTH_VERIFICATION_FAILED", err.Error(), nil)
		return
	}

	usersCol := h.db.DB.Collection(database.ColUsers)
	now := time.Now().UTC()
	var user domain.User
	isNew := false

	filter := bson.M{
		"oauth_provider": identity.Provider,
		"oauth_subject":  identity.Subject,
	}
	err = usersCol.FindOne(r.Context(), filter).Decode(&user)
	if errors.Is(err, mongo.ErrNoDocuments) {
		isNew = true
		user = domain.User{
			ID:            domain.NewULID("usr"),
			Email:         identity.Email,
			Name:          identity.Name,
			AvatarURL:     identity.AvatarURL,
			OAuthProvider: identity.Provider,
			OAuthSubject:  identity.Subject,
			Preferences: domain.UserPreferences{
				Theme:       "dark",
				AccentColor: "#FFFFFF",
				TempUnit:    "C",
				PushEnabled: true,
			},
			FCMTokens: []string{},
			CreatedAt: now,
			UpdatedAt: now,
		}
		if _, insErr := usersCol.InsertOne(r.Context(), user); insErr != nil {
			WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to create user", nil)
			return
		}
	} else if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to query user", nil)
		return
	} else {
		_, _ = usersCol.UpdateOne(r.Context(), bson.M{"_id": user.ID}, bson.M{
			"$set": bson.M{
				"email":      identity.Email,
				"name":       identity.Name,
				"avatar_url": identity.AvatarURL,
				"updated_at": now,
			},
		})
		user.Email = identity.Email
		user.Name = identity.Name
		user.AvatarURL = identity.AvatarURL
	}

	accessToken, rawRefresh, err := h.issueTokenPair(r, user.ID, user.Email, req.DeviceInfo, now)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "TOKEN_ERROR", "Failed to issue session tokens", nil)
		return
	}

	w.Header().Set("Cache-Control", "no-store")
	WriteJSON(w, http.StatusOK, map[string]any{
		"access_token":  accessToken,
		"refresh_token": rawRefresh,
		"expires_in":    h.jwtSvc.AccessTTLSeconds(),
		"is_new_user":   isNew,
		"user": map[string]any{
			"id":         user.ID,
			"email":      user.Email,
			"name":       user.Name,
			"avatar_url": user.AvatarURL,
		},
	})
}

type refreshRequest struct {
	RefreshToken string `json:"refresh_token"`
	DeviceInfo   string `json:"device_info"`
}

// HandleRefresh serves POST /api/v1/auth/refresh with single-use token rotation.
func (h *AuthHandlers) HandleRefresh(w http.ResponseWriter, r *http.Request) {
	var req refreshRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || req.RefreshToken == "" {
		WriteError(w, http.StatusBadRequest, "INVALID_REQUEST", "refresh_token is required", nil)
		return
	}

	tokensCol := h.db.DB.Collection(database.ColRefreshTokens)
	now := time.Now().UTC()
	hash := domain.SHA256Hex(req.RefreshToken)

	// Atomically find and revoke so concurrent replay requests cannot mint multiple sessions.
	var stored domain.RefreshToken
	err := tokensCol.FindOneAndUpdate(
		r.Context(),
		bson.M{
			"token_hash": hash,
			"revoked":    false,
			"expires_at": bson.M{"$gt": now},
		},
		bson.M{"$set": bson.M{"revoked": true}},
		options.FindOneAndUpdate().SetReturnDocument(options.Before),
	).Decode(&stored)
	if err != nil {
		WriteError(w, http.StatusUnauthorized, "INVALID_REFRESH_TOKEN", "Refresh token is invalid, expired, or revoked", nil)
		return
	}

	var user domain.User
	if err := h.db.DB.Collection(database.ColUsers).FindOne(r.Context(), bson.M{"_id": stored.UserID}).Decode(&user); err != nil {
		WriteError(w, http.StatusUnauthorized, "UNAUTHORIZED", "User account no longer exists", nil)
		return
	}

	devInfo := req.DeviceInfo
	if devInfo == "" {
		devInfo = stored.DeviceInfo
	}
	accessToken, newRefresh, err := h.issueTokenPair(r, user.ID, user.Email, devInfo, now)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "TOKEN_ERROR", "Failed to rotate tokens", nil)
		return
	}

	w.Header().Set("Cache-Control", "no-store")
	WriteJSON(w, http.StatusOK, map[string]any{
		"access_token":  accessToken,
		"refresh_token": newRefresh,
		"expires_in":    h.jwtSvc.AccessTTLSeconds(),
	})
}

// HandleLogout serves POST /api/v1/auth/logout.
func (h *AuthHandlers) HandleLogout(w http.ResponseWriter, r *http.Request) {
	var req refreshRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err == nil && req.RefreshToken != "" {
		hash := domain.SHA256Hex(req.RefreshToken)
		_, _ = h.db.DB.Collection(database.ColRefreshTokens).UpdateOne(
			r.Context(),
			bson.M{"token_hash": hash},
			bson.M{"$set": bson.M{"revoked": true}},
		)
	}
	WriteJSON(w, http.StatusOK, map[string]any{"ok": true})
}

// HandleMe serves GET /api/v1/me (protected starter check).
func (h *AuthHandlers) HandleMe(w http.ResponseWriter, r *http.Request) {
	uid := auth.UserIDFromContext(r.Context())
	if h.db == nil {
		WriteJSON(w, http.StatusOK, map[string]any{
			"id":    uid,
			"email": auth.EmailFromContext(r.Context()),
		})
		return
	}
	var user domain.User
	if err := h.db.DB.Collection(database.ColUsers).FindOne(r.Context(), bson.M{"_id": uid}).Decode(&user); err != nil {
		WriteError(w, http.StatusNotFound, "USER_NOT_FOUND", "User not found", nil)
		return
	}
	WriteJSON(w, http.StatusOK, user)
}

var accentHexRe = regexp.MustCompile(`^#[0-9A-Fa-f]{6}$`)

type updatePreferencesReq struct {
	Theme       *string `json:"theme"`
	AccentColor *string `json:"accent_color"`
	TempUnit    *string `json:"temp_unit"`
	PushEnabled *bool   `json:"push_enabled"`
	FCMToken    *string `json:"fcm_token"`
}

// HandleUpdatePreferences serves PATCH /api/v1/me/preferences.
func (h *AuthHandlers) HandleUpdatePreferences(w http.ResponseWriter, r *http.Request) {
	uid := auth.UserIDFromContext(r.Context())
	var req updatePreferencesReq
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "Invalid JSON body", nil)
		return
	}

	set := bson.M{"updated_at": time.Now().UTC()}
	if req.Theme != nil {
		theme := strings.ToLower(strings.TrimSpace(*req.Theme))
		if theme != "dark" && theme != "light" && theme != "system" {
			WriteError(w, http.StatusBadRequest, "INVALID_THEME", "theme must be one of: dark, light, system", nil)
			return
		}
		set["preferences.theme"] = theme
	}
	if req.AccentColor != nil {
		hex := strings.TrimSpace(*req.AccentColor)
		if !accentHexRe.MatchString(hex) {
			WriteError(w, http.StatusBadRequest, "INVALID_ACCENT_COLOR", "accent_color must be a 6-digit hex color like #A3E635", nil)
			return
		}
		set["preferences.accent_color"] = strings.ToUpper(hex)
	}
	if req.TempUnit != nil {
		unit := strings.ToUpper(strings.TrimSpace(*req.TempUnit))
		if unit != "C" && unit != "F" {
			WriteError(w, http.StatusBadRequest, "INVALID_TEMP_UNIT", "temp_unit must be C or F", nil)
			return
		}
		set["preferences.temp_unit"] = unit
	}
	if req.PushEnabled != nil {
		set["preferences.push_enabled"] = *req.PushEnabled
	}

	update := bson.M{"$set": set}
	if req.FCMToken != nil {
		tok := strings.TrimSpace(*req.FCMToken)
		if tok != "" {
			if len(tok) > 512 {
				WriteError(w, http.StatusBadRequest, "INVALID_FCM_TOKEN", "fcm_token exceeds 512 characters", nil)
				return
			}
			update["$addToSet"] = bson.M{"fcm_tokens": tok}
		}
	}

	res, err := h.db.DB.Collection(database.ColUsers).UpdateOne(r.Context(), bson.M{"_id": uid}, update)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to update preferences", nil)
		return
	}
	if res.MatchedCount == 0 {
		WriteError(w, http.StatusNotFound, "USER_NOT_FOUND", "User not found", nil)
		return
	}

	var user domain.User
	if err := h.db.DB.Collection(database.ColUsers).FindOne(r.Context(), bson.M{"_id": uid}).Decode(&user); err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to reload user", nil)
		return
	}
	WriteJSON(w, http.StatusOK, user)
}

func (h *AuthHandlers) issueTokenPair(r *http.Request, userID, email, deviceInfo string, now time.Time) (string, string, error) {
	accessToken, err := h.jwtSvc.SignAccessToken(userID, email)
	if err != nil {
		return "", "", err
	}
	rawRefresh, hashRefresh, err := h.jwtSvc.GenerateRefreshToken()
	if err != nil {
		return "", "", err
	}
	rec := domain.RefreshToken{
		ID:         domain.NewULID("rtk"),
		UserID:     userID,
		TokenHash:  hashRefresh,
		DeviceInfo: deviceInfo,
		ExpiresAt:  h.jwtSvc.RefreshExpiresAt(now),
		Revoked:    false,
		CreatedAt:  now,
	}
	if _, err := h.db.DB.Collection(database.ColRefreshTokens).InsertOne(r.Context(), rec); err != nil {
		return "", "", err
	}
	return accessToken, rawRefresh, nil
}
