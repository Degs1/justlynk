package httpapi

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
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

type ProjectsHandlers struct {
	cfg        config.Config
	db         *database.MongoDB
	deviceAuth *auth.DeviceAuthenticator
	telemetry  *engine.TelemetryEngine
	quotaMu    security.KeyedMutex
}

func (h *ProjectsHandlers) SetTelemetryEngine(t *engine.TelemetryEngine) {
	h.telemetry = t
}

func NewProjectsHandlers(cfg config.Config, db *database.MongoDB, deviceAuth *auth.DeviceAuthenticator) *ProjectsHandlers {
	return &ProjectsHandlers{
		cfg:        cfg,
		db:         db,
		deviceAuth: deviceAuth,
	}
}

// CheckOwner verifies that userID owns projectID (used by /ws/app subscribe guard).
func (h *ProjectsHandlers) CheckOwner(ctx context.Context, userID, projectID string) bool {
	if h.db == nil || userID == "" || projectID == "" {
		return false
	}
	count, err := h.db.DB.Collection(database.ColProjects).CountDocuments(ctx, bson.M{
		"_id":      projectID,
		"owner_id": userID,
	})
	return err == nil && count > 0
}

type projectResponse struct {
	domain.Project
	DeviceCount       int64 `json:"device_count"`
	OnlineDeviceCount int64 `json:"online_device_count"`
}

// HandleLive serves GET /api/v1/live — project with newest telemetry + widget/device/activity summary.
func (h *ProjectsHandlers) HandleLive(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	var prj domain.Project
	findOpts := options.FindOne().SetSort(bson.D{
		{Key: "last_telemetry_at", Value: -1},
		{Key: "updated_at", Value: -1},
	})
	err := h.db.DB.Collection(database.ColProjects).FindOne(r.Context(), bson.M{"owner_id": ownerID}, findOpts).Decode(&prj)
	if errors.Is(err, mongo.ErrNoDocuments) {
		WriteJSON(w, http.StatusOK, map[string]any{"project": nil, "variables": []any{}, "events": []any{}})
		return
	}
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to load live project", nil)
		return
	}

	devCount, onlineCount := h.countDevices(r.Context(), ownerID, prj.ID)

	var vars []domain.Variable
	vc, err := h.db.DB.Collection(database.ColVariables).Find(r.Context(), bson.M{"project_id": prj.ID, "owner_id": ownerID})
	if err == nil {
		_ = vc.All(r.Context(), &vars)
	}
	if vars == nil {
		vars = []domain.Variable{}
	}

	var events []domain.EventLog
	ecOpts := options.Find().SetSort(bson.D{{Key: "ts", Value: -1}}).SetLimit(5)
	ec, err := h.db.DB.Collection(database.ColEventLogs).Find(r.Context(), bson.M{"project_id": prj.ID}, ecOpts)
	if err == nil {
		_ = ec.All(r.Context(), &events)
	}
	if events == nil {
		events = []domain.EventLog{}
	}

	var dash domain.Dashboard
	_ = h.db.DB.Collection(database.ColDashboards).FindOne(r.Context(), bson.M{"project_id": prj.ID, "owner_id": ownerID}).Decode(&dash)

	WriteJSON(w, http.StatusOK, map[string]any{
		"project": projectResponse{
			Project:           prj,
			DeviceCount:       devCount,
			OnlineDeviceCount: onlineCount,
		},
		"widgets":   dash.Widgets,
		"variables": vars,
		"events":    events,
	})
}

// HandleList serves GET /api/v1/projects?q=&sort=.
func (h *ProjectsHandlers) HandleList(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	filter := bson.M{"owner_id": ownerID}

	if q := strings.TrimSpace(r.URL.Query().Get("q")); q != "" {
		if len([]rune(q)) > 128 {
			WriteError(w, http.StatusBadRequest, "INVALID_QUERY", "Search query exceeds 128 characters", nil)
			return
		}
		safe := regexp.QuoteMeta(q)
		filter["name"] = bson.M{"$regex": safe, "$options": "i"}
	}

	sortField := bson.D{{Key: "last_telemetry_at", Value: -1}, {Key: "updated_at", Value: -1}}
	switch r.URL.Query().Get("sort") {
	case "name":
		sortField = bson.D{{Key: "name", Value: 1}}
	case "created":
		sortField = bson.D{{Key: "created_at", Value: -1}}
	}

	cursor, err := h.db.DB.Collection(database.ColProjects).Find(r.Context(), filter, options.Find().SetSort(sortField))
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to list projects", nil)
		return
	}
	var projects []domain.Project
	if err := cursor.All(r.Context(), &projects); err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to decode projects", nil)
		return
	}

	// Single aggregation eliminates the 2*N CountDocuments N+1 loop.
	countsByProject := h.countDevicesBatch(r.Context(), ownerID, projects)
	out := make([]projectResponse, 0, len(projects))
	for _, p := range projects {
		dc := countsByProject[p.ID]
		out = append(out, projectResponse{
			Project:           p,
			DeviceCount:       dc.total,
			OnlineDeviceCount: dc.online,
		})
	}
	WriteJSON(w, http.StatusOK, map[string]any{"projects": out})
}

type createProjectReq struct {
	Name        string `json:"name"`
	Description string `json:"description"`
	Icon        string `json:"icon"`
	TemplateID  string `json:"template_id"`
}

// HandleCreate serves POST /api/v1/projects (returns raw jk_prj_... key ONCE).
func (h *ProjectsHandlers) HandleCreate(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	var req createProjectReq
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "Invalid JSON body", nil)
		return
	}
	name := strings.TrimSpace(req.Name)
	if name == "" || len(name) > 80 {
		WriteError(w, http.StatusBadRequest, "INVALID_NAME", "Project name is required (max 80 chars)", nil)
		return
	}

	unlock := h.quotaMu.Lock(ownerID)
	defer unlock()

	if h.cfg.LimitMaxProjects > 0 {
		count, err := h.db.DB.Collection(database.ColProjects).CountDocuments(r.Context(), bson.M{"owner_id": ownerID})
		if err == nil && count >= int64(h.cfg.LimitMaxProjects) {
			WriteError(w, http.StatusForbidden, "QUOTA_EXCEEDED", "Maximum project limit reached", map[string]any{
				"limit": h.cfg.LimitMaxProjects,
			})
			return
		}
	}

	var tpl *ServerTemplate
	if tid := strings.TrimSpace(req.TemplateID); tid != "" {
		found, ok := FindBuiltInTemplate(tid)
		if !ok {
			WriteError(w, http.StatusNotFound, "TEMPLATE_NOT_FOUND", "Unknown template_id: "+tid, nil)
			return
		}
		tpl = &found
	}

	rawKey, keyHash, keyLast4, err := domain.NewSecretToken("jk_prj")
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "KEY_GEN_FAILED", "Failed to generate project key", nil)
		return
	}
	icon := strings.TrimSpace(req.Icon)
	if icon == "" && tpl != nil {
		icon = tpl.Icon
	}
	if icon == "" {
		icon = "chip"
	}
	desc := strings.TrimSpace(req.Description)
	if desc == "" && tpl != nil {
		desc = tpl.ShortDescription
	}
	now := time.Now().UTC()
	prj := domain.Project{
		ID:          domain.NewShortID("prj", 6),
		OwnerID:     ownerID,
		Name:        name,
		Description: desc,
		Icon:        icon,
		ProjectKey: domain.ProjectKey{
			Hash:      keyHash,
			Last4:     keyLast4,
			Scopes:    []string{"telemetry:write", "command:read"},
			CreatedAt: now,
		},
		Settings: domain.ProjectSettings{
			AllowedProtocols:  []string{"mqtt", "http", "ws"},
			OfflineTimeoutSec: 60,
		},
		CreatedAt: now,
		UpdatedAt: now,
	}

	if _, err := h.db.DB.Collection(database.ColProjects).InsertOne(r.Context(), prj); err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to create project", nil)
		return
	}

	widgets := []domain.DashboardWidget{}
	if tpl != nil {
		varIDByKey := make(map[string]string, len(tpl.Variables))
		varDocs := make([]any, 0, len(tpl.Variables))
		for _, spec := range tpl.Variables {
			vid := domain.NewULID("var")
			varIDByKey[spec.Identifier] = vid
			varDocs = append(varDocs, domain.Variable{
				ID:            vid,
				ProjectID:     prj.ID,
				OwnerID:       ownerID,
				Identifier:    spec.Identifier,
				Label:         spec.Label,
				DataType:      spec.DataType,
				AccessMode:    spec.AccessMode,
				Unit:          spec.Unit,
				DefaultValue:  spec.DefaultValue,
				CurrentValue:  spec.DefaultValue,
				LastUpdatedBy: ownerID,
				UpdatedAt:     now,
				CreatedAt:     now,
			})
		}
		if len(varDocs) > 0 {
			_, _ = h.db.DB.Collection(database.ColVariables).InsertMany(r.Context(), varDocs)
		}

		// Auto-pack template widgets into the 2-column grid.
		colX, rowY, rowMaxH := 0, 0, 1
		for i, wspec := range tpl.Widgets {
			w := wspec.W
			if w < 1 {
				w = 1
			}
			if w > 2 {
				w = 2
			}
			h := wspec.H
			if h < 1 {
				h = 1
			}
			if colX+w > 2 {
				colX = 0
				rowY += rowMaxH
				rowMaxH = 1
			}
			widgets = append(widgets, domain.DashboardWidget{
				ID:          fmt.Sprintf("wdg_%02d", i+1),
				Type:        wspec.Type,
				Label:       wspec.Label,
				VariableID:  varIDByKey[wspec.VariableKey],
				VariableKey: wspec.VariableKey,
				Layout: domain.WidgetLayout{
					X: colX,
					Y: rowY,
					W: w,
					H: h,
				},
				Config: wspec.Config,
			})
			colX += w
			if h > rowMaxH {
				rowMaxH = h
			}
			if colX >= 2 {
				colX = 0
				rowY += rowMaxH
				rowMaxH = 1
			}
		}
	}

	dash := domain.Dashboard{
		ID:          domain.NewULID("dsh"),
		ProjectID:   prj.ID,
		OwnerID:     ownerID,
		GridColumns: 2,
		Widgets:     widgets,
		UpdatedAt:   now,
	}
	_, _ = h.db.DB.Collection(database.ColDashboards).InsertOne(r.Context(), dash)

	WriteJSON(w, http.StatusCreated, map[string]any{
		"project":     prj,
		"project_key": rawKey,
	})
}

// HandleGet serves GET /api/v1/projects/:pid.
func (h *ProjectsHandlers) HandleGet(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	var prj domain.Project
	err := h.db.DB.Collection(database.ColProjects).FindOne(r.Context(), bson.M{"_id": pid, "owner_id": ownerID}).Decode(&prj)
	if errors.Is(err, mongo.ErrNoDocuments) {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to load project", nil)
		return
	}
	total, online := h.countDevices(r.Context(), ownerID, prj.ID)
	WriteJSON(w, http.StatusOK, projectResponse{
		Project:           prj,
		DeviceCount:       total,
		OnlineDeviceCount: online,
	})
}

type updateProjectReq struct {
	Name              *string  `json:"name"`
	Description       *string  `json:"description"`
	AllowedProtocols  []string `json:"allowed_protocols"`
	OfflineTimeoutSec *int     `json:"offline_timeout_sec"`
}

// HandleUpdate serves PATCH /api/v1/projects/:pid.
func (h *ProjectsHandlers) HandleUpdate(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	var req updateProjectReq
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "Invalid JSON body", nil)
		return
	}

	set := bson.M{"updated_at": time.Now().UTC()}
	if req.Name != nil {
		name := strings.TrimSpace(*req.Name)
		if name == "" || len(name) > 80 {
			WriteError(w, http.StatusBadRequest, "INVALID_NAME", "Project name must be 1..80 characters", nil)
			return
		}
		set["name"] = name
	}
	if req.Description != nil {
		set["description"] = strings.TrimSpace(*req.Description)
	}
	if req.AllowedProtocols != nil {
		if len(req.AllowedProtocols) == 0 {
			WriteError(w, http.StatusBadRequest, "INVALID_PROTOCOLS", "At least one protocol must be enabled", nil)
			return
		}
		for _, p := range req.AllowedProtocols {
			if !security.ValidProtocol(p) {
				WriteError(w, http.StatusBadRequest, "INVALID_PROTOCOL", "Unsupported protocol: "+p, nil)
				return
			}
		}
		set["settings.allowed_protocols"] = req.AllowedProtocols
	}
	if req.OfflineTimeoutSec != nil {
		if *req.OfflineTimeoutSec < 15 || *req.OfflineTimeoutSec > 3600 {
			WriteError(w, http.StatusBadRequest, "INVALID_TIMEOUT", "offline_timeout_sec must be between 15 and 3600", nil)
			return
		}
		set["settings.offline_timeout_sec"] = *req.OfflineTimeoutSec
	}

	res, err := h.db.DB.Collection(database.ColProjects).UpdateOne(
		r.Context(),
		bson.M{"_id": pid, "owner_id": ownerID},
		bson.M{"$set": set},
	)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to update project", nil)
		return
	}
	if res.MatchedCount == 0 {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}
	if h.deviceAuth != nil && req.AllowedProtocols != nil {
		h.deviceAuth.InvalidateProject(pid)
	}
	h.HandleGet(w, r)
}

// HandleRotateKey serves POST /api/v1/projects/:pid/key/rotate.
func (h *ProjectsHandlers) HandleRotateKey(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	rawKey, keyHash, keyLast4, err := domain.NewSecretToken("jk_prj")
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "KEY_GEN_FAILED", "Failed to generate key", nil)
		return
	}
	now := time.Now().UTC()
	res, err := h.db.DB.Collection(database.ColProjects).UpdateOne(
		r.Context(),
		bson.M{"_id": pid, "owner_id": ownerID},
		bson.M{
			"$set": bson.M{
				"project_key.hash":       keyHash,
				"project_key.last4":      keyLast4,
				"project_key.created_at": now,
				"updated_at":             now,
			},
		},
	)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to rotate project key", nil)
		return
	}
	if res.MatchedCount == 0 {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}
	WriteJSON(w, http.StatusOK, map[string]any{
		"project_key": rawKey,
		"last4":       keyLast4,
	})
}

// HandleDelete serves DELETE /api/v1/projects/:pid with owner-scoped cascade delete.
func (h *ProjectsHandlers) HandleDelete(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	res, err := h.db.DB.Collection(database.ColProjects).DeleteOne(r.Context(), bson.M{"_id": pid, "owner_id": ownerID})
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to delete project", nil)
		return
	}
	if res.DeletedCount == 0 {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}

	_, _ = h.db.DB.Collection(database.ColDevices).DeleteMany(r.Context(), bson.M{"project_id": pid, "owner_id": ownerID})
	_, _ = h.db.DB.Collection(database.ColVariables).DeleteMany(r.Context(), bson.M{"project_id": pid, "owner_id": ownerID})
	_, _ = h.db.DB.Collection(database.ColDashboards).DeleteMany(r.Context(), bson.M{"project_id": pid, "owner_id": ownerID})
	_, _ = h.db.DB.Collection(database.ColAutomations).DeleteMany(r.Context(), bson.M{"project_id": pid, "owner_id": ownerID})
	_, _ = h.db.DB.Collection(database.ColEventLogs).DeleteMany(r.Context(), bson.M{"project_id": pid})

	if h.deviceAuth != nil {
		h.deviceAuth.InvalidateProject(pid)
	}
	if h.telemetry != nil {
		h.telemetry.InvalidateProject(pid)
	}
	WriteJSON(w, http.StatusOK, map[string]any{"ok": true})
}

type deviceCounts struct {
	total  int64
	online int64
}

func (h *ProjectsHandlers) countDevicesBatch(ctx context.Context, ownerID string, projects []domain.Project) map[string]deviceCounts {
	out := make(map[string]deviceCounts, len(projects))
	if len(projects) == 0 {
		return out
	}
	pids := make([]string, 0, len(projects))
	for _, p := range projects {
		pids = append(pids, p.ID)
	}
	pipe := mongo.Pipeline{
		bson.D{{Key: "$match", Value: bson.M{
			"owner_id":   ownerID,
			"project_id": bson.M{"$in": pids},
		}}},
		bson.D{{Key: "$group", Value: bson.M{
			"_id":   "$project_id",
			"total": bson.M{"$sum": 1},
			"online": bson.M{"$sum": bson.M{
				"$cond": bson.A{bson.M{"$eq": bson.A{"$status", "online"}}, 1, 0},
			}},
		}}},
	}
	cur, err := h.db.DB.Collection(database.ColDevices).Aggregate(ctx, pipe)
	if err != nil {
		return out
	}
	var rows []struct {
		ID     string `bson:"_id"`
		Total  int64  `bson:"total"`
		Online int64  `bson:"online"`
	}
	if err := cur.All(ctx, &rows); err == nil {
		for _, r := range rows {
			out[r.ID] = deviceCounts{total: r.Total, online: r.Online}
		}
	}
	return out
}

func (h *ProjectsHandlers) countDevices(ctx context.Context, ownerID, projectID string) (int64, int64) {
	total, _ := h.db.DB.Collection(database.ColDevices).CountDocuments(ctx, bson.M{
		"project_id": projectID,
		"owner_id":   ownerID,
	})
	online, _ := h.db.DB.Collection(database.ColDevices).CountDocuments(ctx, bson.M{
		"project_id": projectID,
		"owner_id":   ownerID,
		"status":     "online",
	})
	return total, online
}
