package httpapi

import (
	"encoding/json"
	"errors"
	"net/http"
	"regexp"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/config"
	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"github.com/justlynk/backend/internal/engine"
	"github.com/justlynk/backend/internal/security"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type VariablesHandlers struct {
	cfg       config.Config
	db        *database.MongoDB
	commands  *engine.CommandRouter
	telemetry *engine.TelemetryEngine
	quotaMu   security.KeyedMutex
}

func (h *VariablesHandlers) SetTelemetryEngine(t *engine.TelemetryEngine) {
	h.telemetry = t
}

func NewVariablesHandlers(cfg config.Config, db *database.MongoDB, commands *engine.CommandRouter) *VariablesHandlers {
	return &VariablesHandlers{
		cfg:      cfg,
		db:       db,
		commands: commands,
	}
}

func (h *VariablesHandlers) ensureProjectOwner(r *http.Request, ownerID, pid string) bool {
	count, err := h.db.DB.Collection(database.ColProjects).CountDocuments(r.Context(), bson.M{
		"_id":      pid,
		"owner_id": ownerID,
	})
	return err == nil && count > 0
}

// HandleList serves GET /api/v1/projects/:pid/variables?type=&q=.
func (h *VariablesHandlers) HandleList(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	if !h.ensureProjectOwner(r, ownerID, pid) {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}

	filter := bson.M{"project_id": pid, "owner_id": ownerID}
	if t := strings.TrimSpace(r.URL.Query().Get("type")); t != "" {
		filter["data_type"] = t
	}
	if q := strings.TrimSpace(r.URL.Query().Get("q")); q != "" {
		if len([]rune(q)) > 128 {
			WriteError(w, http.StatusBadRequest, "INVALID_QUERY", "Search query exceeds 128 characters", nil)
			return
		}
		safe := regexp.QuoteMeta(q)
		filter["$or"] = []bson.M{
			{"identifier": bson.M{"$regex": safe, "$options": "i"}},
			{"label": bson.M{"$regex": safe, "$options": "i"}},
		}
	}

	cursor, err := h.db.DB.Collection(database.ColVariables).Find(r.Context(), filter)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to list variables", nil)
		return
	}
	var vars []domain.Variable
	if err := cursor.All(r.Context(), &vars); err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to decode variables", nil)
		return
	}
	if vars == nil {
		vars = []domain.Variable{}
	}
	WriteJSON(w, http.StatusOK, map[string]any{"variables": vars})
}

type createVariableReq struct {
	Identifier   string `json:"identifier"`
	Label        string `json:"label"`
	DataType     string `json:"data_type"`
	AccessMode   string `json:"access_mode"`
	Unit         string `json:"unit"`
	DefaultValue any    `json:"default_value"`
}

// HandleCreate serves POST /api/v1/projects/:pid/variables.
func (h *VariablesHandlers) HandleCreate(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	if !h.ensureProjectOwner(r, ownerID, pid) {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}

	unlock := h.quotaMu.Lock(pid)
	defer unlock()

	if h.cfg.LimitMaxVariablesPerProject > 0 {
		count, err := h.db.DB.Collection(database.ColVariables).CountDocuments(r.Context(), bson.M{"project_id": pid, "owner_id": ownerID})
		if err == nil && count >= int64(h.cfg.LimitMaxVariablesPerProject) {
			WriteError(w, http.StatusForbidden, "QUOTA_EXCEEDED", "Maximum variables per project reached", map[string]any{
				"limit": h.cfg.LimitMaxVariablesPerProject,
			})
			return
		}
	}

	var req createVariableReq
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "Invalid JSON body", nil)
		return
	}
	ident := strings.TrimSpace(req.Identifier)
	if !security.ValidVariableIdentifier(ident) {
		WriteError(w, http.StatusBadRequest, "INVALID_IDENTIFIER", "Identifier must match ^[a-z][a-z0-9_]{0,47}$", nil)
		return
	}
	if !security.ValidDataType(req.DataType) {
		WriteError(w, http.StatusBadRequest, "INVALID_DATA_TYPE", "data_type must be float, integer, boolean, or string", nil)
		return
	}
	mode := req.AccessMode
	if mode == "" {
		mode = "rw"
	}
	if !security.ValidAccessMode(mode) {
		WriteError(w, http.StatusBadRequest, "INVALID_ACCESS_MODE", "access_mode must be rw, telemetry_only, or command_only", nil)
		return
	}
	label := strings.TrimSpace(req.Label)
	if label == "" {
		label = ident
	}

	defaultVal := req.DefaultValue
	if defaultVal == nil {
		switch req.DataType {
		case "float":
			defaultVal = 0.0
		case "integer":
			defaultVal = int64(0)
		case "boolean":
			defaultVal = false
		default:
			defaultVal = ""
		}
	}
	coerced, err := security.CoerceVariableValue(req.DataType, defaultVal)
	if err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_DEFAULT_VALUE", err.Error(), nil)
		return
	}

	now := time.Now().UTC()
	v := domain.Variable{
		ID:            domain.NewULID("var"),
		ProjectID:     pid,
		OwnerID:       ownerID,
		Identifier:    ident,
		Label:         label,
		DataType:      req.DataType,
		AccessMode:    mode,
		Unit:          strings.TrimSpace(req.Unit),
		DefaultValue:  coerced,
		CurrentValue:  coerced,
		LastUpdatedBy: ownerID,
		UpdatedAt:     now,
		CreatedAt:     now,
	}

	if _, err := h.db.DB.Collection(database.ColVariables).InsertOne(r.Context(), v); err != nil {
		if mongo.IsDuplicateKeyError(err) {
			WriteError(w, http.StatusConflict, "VARIABLE_EXISTS", "A variable with this identifier already exists in the project", nil)
			return
		}
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to create variable", nil)
		return
	}
	if h.telemetry != nil {
		h.telemetry.InvalidateProject(pid)
	}
	WriteJSON(w, http.StatusCreated, v)
}

type updateVariableReq struct {
	Label        *string `json:"label"`
	AccessMode   *string `json:"access_mode"`
	Unit         *string `json:"unit"`
	DefaultValue any     `json:"default_value"`
}

// HandleUpdate serves PATCH /api/v1/projects/:pid/variables/:vid.
func (h *VariablesHandlers) HandleUpdate(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	vid := chi.URLParam(r, "vid")

	var existing domain.Variable
	err := h.db.DB.Collection(database.ColVariables).FindOne(r.Context(), bson.M{
		"_id":        vid,
		"project_id": pid,
		"owner_id":   ownerID,
	}).Decode(&existing)
	if errors.Is(err, mongo.ErrNoDocuments) {
		WriteError(w, http.StatusNotFound, "VARIABLE_NOT_FOUND", "Variable not found", nil)
		return
	}
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to load variable", nil)
		return
	}

	var req updateVariableReq
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "Invalid JSON body", nil)
		return
	}

	set := bson.M{"updated_at": time.Now().UTC()}
	if req.Label != nil {
		set["label"] = strings.TrimSpace(*req.Label)
	}
	if req.Unit != nil {
		set["unit"] = strings.TrimSpace(*req.Unit)
	}
	if req.AccessMode != nil {
		if !security.ValidAccessMode(*req.AccessMode) {
			WriteError(w, http.StatusBadRequest, "INVALID_ACCESS_MODE", "Invalid access_mode", nil)
			return
		}
		set["access_mode"] = *req.AccessMode
	}
	if req.DefaultValue != nil {
		coerced, err := security.CoerceVariableValue(existing.DataType, req.DefaultValue)
		if err != nil {
			WriteError(w, http.StatusBadRequest, "INVALID_DEFAULT_VALUE", err.Error(), nil)
			return
		}
		set["default_value"] = coerced
	}

	_, err = h.db.DB.Collection(database.ColVariables).UpdateOne(r.Context(), bson.M{"_id": vid, "owner_id": ownerID}, bson.M{"$set": set})
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to update variable", nil)
		return
	}
	if h.telemetry != nil {
		h.telemetry.InvalidateProject(pid)
	}
	_ = h.db.DB.Collection(database.ColVariables).FindOne(r.Context(), bson.M{"_id": vid, "owner_id": ownerID}).Decode(&existing)
	WriteJSON(w, http.StatusOK, existing)
}

// HandleDelete serves DELETE /api/v1/projects/:pid/variables/:vid.
func (h *VariablesHandlers) HandleDelete(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	vid := chi.URLParam(r, "vid")

	res, err := h.db.DB.Collection(database.ColVariables).DeleteOne(r.Context(), bson.M{
		"_id":        vid,
		"project_id": pid,
		"owner_id":   ownerID,
	})
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to delete variable", nil)
		return
	}
	if res.DeletedCount == 0 {
		WriteError(w, http.StatusNotFound, "VARIABLE_NOT_FOUND", "Variable not found", nil)
		return
	}
	if h.telemetry != nil {
		h.telemetry.InvalidateProject(pid)
	}
	WriteJSON(w, http.StatusOK, map[string]any{"ok": true})
}

type sendCommandReq struct {
	Value any `json:"value"`
}

// HandleCommand serves POST /api/v1/projects/:pid/variables/:key/command.
func (h *VariablesHandlers) HandleCommand(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	key := chi.URLParam(r, "key")

	var req sendCommandReq
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "Invalid JSON body", nil)
		return
	}
	cmd, err := h.commands.DispatchCommand(r.Context(), ownerID, pid, key, req.Value)
	if err != nil {
		switch {
		case errors.Is(err, engine.ErrDeviceOffline):
			WriteError(w, http.StatusConflict, "DEVICE_OFFLINE", err.Error(), nil)
		case errors.Is(err, engine.ErrVariableNotFound):
			WriteError(w, http.StatusNotFound, "VARIABLE_NOT_FOUND", err.Error(), nil)
		case errors.Is(err, engine.ErrCommandDisallowed):
			WriteError(w, http.StatusBadRequest, "COMMAND_DISALLOWED", err.Error(), nil)
		default:
			WriteError(w, http.StatusBadRequest, "COMMAND_FAILED", err.Error(), nil)
		}
		return
	}
	WriteJSON(w, http.StatusOK, map[string]any{
		"ok":      true,
		"command": cmd,
		"status":  "delivered",
	})
}

type HistoryPoint struct {
	TS    string `json:"ts"`
	Value any    `json:"value"`
}

// HandleHistory serves GET /api/v1/projects/{pid}/variables/{key}/history?range=24h.
// Enforces owner scoping, a 3000-row scan cap, and downsamples to <= 300 points.
func (h *VariablesHandlers) HandleHistory(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	key := chi.URLParam(r, "key")
	if !h.ensureProjectOwner(r, ownerID, pid) {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}

	rng := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("range")))
	var lookback time.Duration
	switch rng {
	case "1h":
		lookback = time.Hour
	case "6h":
		lookback = 6 * time.Hour
	case "7d":
		lookback = 7 * 24 * time.Hour
	case "", "24h":
		rng = "24h"
		lookback = 24 * time.Hour
	default:
		WriteError(w, http.StatusBadRequest, "INVALID_RANGE", "range must be one of: 1h, 6h, 24h, 7d", nil)
		return
	}

	since := time.Now().UTC().Add(-lookback)
	findOpts := options.Find().
		SetSort(bson.D{{Key: "ts", Value: 1}}).
		SetLimit(3000)
	cursor, err := h.db.DB.Collection(database.ColTelemetryHistory).Find(r.Context(), bson.M{
		"meta.project_id":   pid,
		"meta.variable_key": key,
		"ts":                bson.M{"$gte": since},
	}, findOpts)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to query telemetry history", nil)
		return
	}

	var raw []domain.TelemetryPoint
	if err := cursor.All(r.Context(), &raw); err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to decode telemetry history", nil)
		return
	}

	points := downsampleHistory(raw, 300)
	WriteJSON(w, http.StatusOK, map[string]any{
		"variable": key,
		"range":    rng,
		"points":   points,
	})
}

func downsampleHistory(raw []domain.TelemetryPoint, maxPoints int) []HistoryPoint {
	if len(raw) == 0 {
		return []HistoryPoint{}
	}
	if maxPoints <= 0 || len(raw) <= maxPoints {
		out := make([]HistoryPoint, len(raw))
		for i, pt := range raw {
			out[i] = HistoryPoint{
				TS:    pt.TS.UTC().Format(time.RFC3339),
				Value: pt.Value,
			}
		}
		return out
	}

	out := make([]HistoryPoint, 0, maxPoints)
	step := float64(len(raw)-1) / float64(maxPoints-1)
	for i := 0; i < maxPoints; i++ {
		idx := int(float64(i)*step + 0.5)
		if idx >= len(raw) {
			idx = len(raw) - 1
		}
		pt := raw[idx]
		out = append(out, HistoryPoint{
			TS:    pt.TS.UTC().Format(time.RFC3339),
			Value: pt.Value,
		})
	}
	return out
}
