package httpapi

import (
	"encoding/json"
	"errors"
	"fmt"
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/config"
	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"github.com/justlynk/backend/internal/security"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

var validOperators = map[string]bool{
	"eq":  true,
	"neq": true,
	"gt":  true,
	"gte": true,
	"lt":  true,
	"lte": true,
}

type AutomationsHandlers struct {
	cfg     config.Config
	db      *database.MongoDB
	quotaMu security.KeyedMutex
}

func NewAutomationsHandlers(cfg config.Config, db *database.MongoDB) *AutomationsHandlers {
	return &AutomationsHandlers{cfg: cfg, db: db}
}

// HandleList serves GET /api/v1/projects/{pid}/automations.
func (h *AutomationsHandlers) HandleList(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")

	count, err := h.db.DB.Collection(database.ColProjects).CountDocuments(r.Context(), bson.M{
		"_id":      pid,
		"owner_id": ownerID,
	})
	if err != nil || count == 0 {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}

	opts := options.Find().SetSort(bson.D{{Key: "created_at", Value: -1}})
	cursor, err := h.db.DB.Collection(database.ColAutomations).Find(r.Context(), bson.M{
		"project_id": pid,
		"owner_id":   ownerID,
	}, opts)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to list automations", nil)
		return
	}
	var automations []domain.Automation
	if err := cursor.All(r.Context(), &automations); err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to decode automations", nil)
		return
	}
	if automations == nil {
		automations = []domain.Automation{}
	}
	WriteJSON(w, http.StatusOK, map[string]any{"automations": automations})
}

type createAutomationReq struct {
	Name        string                    `json:"name"`
	Enabled     *bool                     `json:"enabled"`
	CooldownSec *int                      `json:"cooldown_sec"`
	Trigger     domain.AutomationTrigger  `json:"trigger"`
	Actions     []domain.AutomationAction `json:"actions"`
}

// HandleCreate serves POST /api/v1/projects/{pid}/automations.
func (h *AutomationsHandlers) HandleCreate(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")

	count, err := h.db.DB.Collection(database.ColProjects).CountDocuments(r.Context(), bson.M{
		"_id":      pid,
		"owner_id": ownerID,
	})
	if err != nil || count == 0 {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}

	unlock := h.quotaMu.Lock(pid)
	defer unlock()

	if h.cfg.LimitMaxAutomationsPerProject > 0 {
		curCount, err := h.db.DB.Collection(database.ColAutomations).CountDocuments(r.Context(), bson.M{
			"project_id": pid,
			"owner_id":   ownerID,
		})
		if err == nil && curCount >= int64(h.cfg.LimitMaxAutomationsPerProject) {
			WriteError(w, http.StatusForbidden, "QUOTA_EXCEEDED", "Maximum automations per project reached", map[string]any{
				"limit": h.cfg.LimitMaxAutomationsPerProject,
			})
			return
		}
	}

	var req createAutomationReq
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "Invalid JSON body", nil)
		return
	}

	name := strings.TrimSpace(req.Name)
	if name == "" || len(name) > 80 {
		WriteError(w, http.StatusBadRequest, "INVALID_NAME", "Automation name must be 1..80 characters", nil)
		return
	}

	cooldown := 300
	if req.CooldownSec != nil {
		cooldown = *req.CooldownSec
	}
	if cooldown < 10 || cooldown > 86400 {
		WriteError(w, http.StatusBadRequest, "INVALID_COOLDOWN", "cooldown_sec must be between 10 and 86400", nil)
		return
	}

	if err := validateAutomationTrigger(&req.Trigger); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_TRIGGER", err.Error(), nil)
		return
	}
	if err := validateAutomationActions(req.Actions); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_ACTIONS", err.Error(), nil)
		return
	}

	enabled := true
	if req.Enabled != nil {
		enabled = *req.Enabled
	}

	rule := domain.Automation{
		ID:          domain.NewULID("aut"),
		ProjectID:   pid,
		OwnerID:     ownerID,
		Name:        name,
		Enabled:     enabled,
		CooldownSec: cooldown,
		Trigger:     req.Trigger,
		Actions:     req.Actions,
		RunCount:    0,
		CreatedAt:   time.Now().UTC(),
	}

	if _, err := h.db.DB.Collection(database.ColAutomations).InsertOne(r.Context(), rule); err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to create automation", nil)
		return
	}
	WriteJSON(w, http.StatusCreated, rule)
}

type updateAutomationReq struct {
	Name        *string                    `json:"name"`
	Enabled     *bool                      `json:"enabled"`
	CooldownSec *int                       `json:"cooldown_sec"`
	Trigger     *domain.AutomationTrigger  `json:"trigger"`
	Actions     *[]domain.AutomationAction `json:"actions"`
}

// HandleUpdate serves PATCH /api/v1/projects/{pid}/automations/{aid}.
func (h *AutomationsHandlers) HandleUpdate(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	aid := chi.URLParam(r, "aid")

	var req updateAutomationReq
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "Invalid JSON body", nil)
		return
	}

	set := bson.M{}
	if req.Name != nil {
		name := strings.TrimSpace(*req.Name)
		if name == "" || len(name) > 80 {
			WriteError(w, http.StatusBadRequest, "INVALID_NAME", "Automation name must be 1..80 characters", nil)
			return
		}
		set["name"] = name
	}
	if req.Enabled != nil {
		set["enabled"] = *req.Enabled
	}
	if req.CooldownSec != nil {
		if *req.CooldownSec < 10 || *req.CooldownSec > 86400 {
			WriteError(w, http.StatusBadRequest, "INVALID_COOLDOWN", "cooldown_sec must be between 10 and 86400", nil)
			return
		}
		set["cooldown_sec"] = *req.CooldownSec
	}
	if req.Trigger != nil {
		if err := validateAutomationTrigger(req.Trigger); err != nil {
			WriteError(w, http.StatusBadRequest, "INVALID_TRIGGER", err.Error(), nil)
			return
		}
		set["trigger"] = *req.Trigger
	}
	if req.Actions != nil {
		if err := validateAutomationActions(*req.Actions); err != nil {
			WriteError(w, http.StatusBadRequest, "INVALID_ACTIONS", err.Error(), nil)
			return
		}
		set["actions"] = *req.Actions
	}
	if len(set) == 0 {
		WriteError(w, http.StatusBadRequest, "EMPTY_UPDATE", "No fields provided to update", nil)
		return
	}

	res, err := h.db.DB.Collection(database.ColAutomations).UpdateOne(
		r.Context(),
		bson.M{"_id": aid, "project_id": pid, "owner_id": ownerID},
		bson.M{"$set": set},
	)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to update automation", nil)
		return
	}
	if res.MatchedCount == 0 {
		WriteError(w, http.StatusNotFound, "AUTOMATION_NOT_FOUND", "Automation not found", nil)
		return
	}

	var updated domain.Automation
	err = h.db.DB.Collection(database.ColAutomations).FindOne(
		r.Context(),
		bson.M{"_id": aid, "project_id": pid, "owner_id": ownerID},
	).Decode(&updated)
	if errors.Is(err, mongo.ErrNoDocuments) {
		WriteError(w, http.StatusNotFound, "AUTOMATION_NOT_FOUND", "Automation not found", nil)
		return
	}
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to reload automation", nil)
		return
	}
	WriteJSON(w, http.StatusOK, updated)
}

// HandleDelete serves DELETE /api/v1/projects/{pid}/automations/{aid}.
func (h *AutomationsHandlers) HandleDelete(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	aid := chi.URLParam(r, "aid")

	res, err := h.db.DB.Collection(database.ColAutomations).DeleteOne(r.Context(), bson.M{
		"_id":        aid,
		"project_id": pid,
		"owner_id":   ownerID,
	})
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to delete automation", nil)
		return
	}
	if res.DeletedCount == 0 {
		WriteError(w, http.StatusNotFound, "AUTOMATION_NOT_FOUND", "Automation not found", nil)
		return
	}
	WriteJSON(w, http.StatusOK, map[string]any{"ok": true})
}

func validateAutomationTrigger(t *domain.AutomationTrigger) error {
	switch t.Type {
	case "variable_condition":
		t.VariableKey = strings.TrimSpace(t.VariableKey)
		if t.VariableKey == "" {
			return errors.New("trigger.variable_key is required for variable_condition")
		}
		if !validOperators[t.Operator] {
			return errors.New("trigger.operator must be one of: eq, neq, gt, gte, lt, lte")
		}
		if t.Threshold == nil {
			return errors.New("trigger.threshold is required for variable_condition")
		}
		return nil
	case "device_status":
		if t.Status != "online" && t.Status != "offline" {
			return errors.New("trigger.status must be online or offline")
		}
		if t.DurationSec < 0 || t.DurationSec > 86400 {
			return errors.New("trigger.duration_sec must be between 0 and 86400")
		}
		t.DeviceID = strings.TrimSpace(t.DeviceID)
		return nil
	default:
		return errors.New("trigger.type must be variable_condition or device_status")
	}
}

func validateAutomationActions(actions []domain.AutomationAction) error {
	if len(actions) < 1 || len(actions) > 5 {
		return errors.New("actions must contain between 1 and 5 items")
	}
	for i := range actions {
		a := &actions[i]
		switch a.Type {
		case "set_variable":
			a.VariableKey = strings.TrimSpace(a.VariableKey)
			if a.VariableKey == "" {
				return fmt.Errorf("actions[%d].variable_key is required for set_variable", i)
			}
			if a.Value == nil {
				return fmt.Errorf("actions[%d].value is required for set_variable", i)
			}
		case "push_notification":
			a.Message = strings.TrimSpace(a.Message)
			if len(a.Message) > 240 {
				return fmt.Errorf("actions[%d].message exceeds 240 characters", i)
			}
		default:
			return fmt.Errorf("actions[%d].type must be set_variable or push_notification", i)
		}
	}
	return nil
}
