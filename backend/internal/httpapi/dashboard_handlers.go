package httpapi

import (
	"encoding/json"
	"errors"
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

const hardMaxWidgetsPerDashboard = 60

type DashboardHandlers struct {
	cfg config.Config
	db  *database.MongoDB
}

func NewDashboardHandlers(cfg config.Config, db *database.MongoDB) *DashboardHandlers {
	return &DashboardHandlers{cfg: cfg, db: db}
}

func (h *DashboardHandlers) ensureProjectOwner(r *http.Request, ownerID, pid string) bool {
	count, err := h.db.DB.Collection(database.ColProjects).CountDocuments(r.Context(), bson.M{
		"_id":      pid,
		"owner_id": ownerID,
	})
	return err == nil && count > 0
}

// HandleGet serves GET /api/v1/projects/{pid}/dashboard.
func (h *DashboardHandlers) HandleGet(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	if !h.ensureProjectOwner(r, ownerID, pid) {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}

	var dash domain.Dashboard
	err := h.db.DB.Collection(database.ColDashboards).FindOne(r.Context(), bson.M{
		"project_id": pid,
		"owner_id":   ownerID,
	}).Decode(&dash)
	if errors.Is(err, mongo.ErrNoDocuments) {
		dash = domain.Dashboard{
			ID:          domain.NewULID("dsh"),
			ProjectID:   pid,
			OwnerID:     ownerID,
			GridColumns: 2,
			Widgets:     []domain.DashboardWidget{},
			UpdatedAt:   time.Now().UTC(),
		}
	} else if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to load dashboard", nil)
		return
	}
	if dash.Widgets == nil {
		dash.Widgets = []domain.DashboardWidget{}
	}

	values := map[string]any{}
	cursor, err := h.db.DB.Collection(database.ColVariables).Find(r.Context(), bson.M{
		"project_id": pid,
		"owner_id":   ownerID,
	})
	if err == nil {
		var vars []domain.Variable
		if err := cursor.All(r.Context(), &vars); err == nil {
			for _, v := range vars {
				values[v.Identifier] = v.CurrentValue
			}
		}
	}

	WriteJSON(w, http.StatusOK, map[string]any{
		"dashboard": dash,
		"values":    values,
	})
}

type putDashboardReq struct {
	GridColumns int                      `json:"grid_columns"`
	Widgets     []domain.DashboardWidget `json:"widgets"`
}

// HandlePut serves PUT /api/v1/projects/{pid}/dashboard with strict widget validation.
func (h *DashboardHandlers) HandlePut(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	if !h.ensureProjectOwner(r, ownerID, pid) {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}

	var req putDashboardReq
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "Invalid JSON body", nil)
		return
	}
	if req.Widgets == nil {
		req.Widgets = []domain.DashboardWidget{}
	}
	if len(req.Widgets) > hardMaxWidgetsPerDashboard {
		WriteError(w, http.StatusBadRequest, "TOO_MANY_WIDGETS", "Dashboard exceeds safety limit of 60 widgets", nil)
		return
	}
	if h.cfg.LimitMaxWidgetsPerDashboard > 0 && len(req.Widgets) > h.cfg.LimitMaxWidgetsPerDashboard {
		WriteError(w, http.StatusForbidden, "QUOTA_EXCEEDED", "Maximum widgets per dashboard reached", map[string]any{
			"limit": h.cfg.LimitMaxWidgetsPerDashboard,
		})
		return
	}

	seenIDs := make(map[string]bool, len(req.Widgets))
	for i := range req.Widgets {
		wdg := &req.Widgets[i]
		wdg.ID = strings.TrimSpace(wdg.ID)
		if wdg.ID == "" {
			WriteError(w, http.StatusBadRequest, "INVALID_WIDGET", "Each widget must have a non-empty id", nil)
			return
		}
		if seenIDs[wdg.ID] {
			WriteError(w, http.StatusBadRequest, "DUPLICATE_WIDGET_ID", "Duplicate widget id: "+wdg.ID, nil)
			return
		}
		seenIDs[wdg.ID] = true

		if !security.ValidWidgetType(wdg.Type) {
			WriteError(w, http.StatusBadRequest, "INVALID_WIDGET_TYPE", "Unsupported widget type: "+wdg.Type, nil)
			return
		}
		if wdg.Layout.W < 1 || wdg.Layout.W > 2 || wdg.Layout.H < 1 || wdg.Layout.H > 2 {
			WriteError(w, http.StatusBadRequest, "INVALID_WIDGET_LAYOUT", "Widget layout w and h must be 1 or 2", nil)
			return
		}
	}

	cols := req.GridColumns
	if cols <= 0 || cols > 4 {
		cols = 2
	}
	now := time.Now().UTC()

	filter := bson.M{"project_id": pid, "owner_id": ownerID}
	update := bson.M{
		"$set": bson.M{
			"grid_columns": cols,
			"widgets":      req.Widgets,
			"updated_at":   now,
		},
		"$setOnInsert": bson.M{
			"_id":        domain.NewULID("dsh"),
			"project_id": pid,
			"owner_id":   ownerID,
		},
	}
	opts := options.UpdateOne().SetUpsert(true)
	if _, err := h.db.DB.Collection(database.ColDashboards).UpdateOne(r.Context(), filter, update, opts); err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to save dashboard", nil)
		return
	}

	var saved domain.Dashboard
	_ = h.db.DB.Collection(database.ColDashboards).FindOne(r.Context(), filter).Decode(&saved)
	WriteJSON(w, http.StatusOK, map[string]any{"dashboard": saved})
}
