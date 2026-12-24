package auth

import (
	"context"
	"encoding/json"
	"net/http"
	"strings"
)

type ctxKey string

const (
	ctxUserIDKey ctxKey = "justlynk_user_id"
	ctxEmailKey  ctxKey = "justlynk_user_email"
)

// UserIDFromContext returns the authenticated usr_... ID stored by RequireAuth.
func UserIDFromContext(ctx context.Context) string {
	v, _ := ctx.Value(ctxUserIDKey).(string)
	return v
}

// EmailFromContext returns the authenticated user's email stored by RequireAuth.
func EmailFromContext(ctx context.Context) string {
	v, _ := ctx.Value(ctxEmailKey).(string)
	return v
}

// RequireAuth validates Authorization: Bearer <access_token> using JWTService
// and responds with the locked API_CONTRACT.md error envelope on failure.
func RequireAuth(jwtSvc *JWTService) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			raw := r.Header.Get("Authorization")
			if raw == "" || !strings.HasPrefix(raw, "Bearer ") {
				writeUnauthorized(w, "Missing Bearer access token")
				return
			}
			tokenStr := strings.TrimSpace(strings.TrimPrefix(raw, "Bearer "))
			claims, err := jwtSvc.VerifyAccessToken(tokenStr)
			if err != nil {
				writeUnauthorized(w, "Access token is invalid or expired")
				return
			}
			ctx := context.WithValue(r.Context(), ctxUserIDKey, claims.UserID)
			ctx = context.WithValue(ctx, ctxEmailKey, claims.Email)
			next.ServeHTTP(w, r.WithContext(ctx))
		})
	}
}

func writeUnauthorized(w http.ResponseWriter, msg string) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusUnauthorized)
	_ = json.NewEncoder(w).Encode(map[string]any{
		"error": map[string]any{
			"code":    "UNAUTHORIZED",
			"message": msg,
			"details": map[string]any{},
		},
	})
}
