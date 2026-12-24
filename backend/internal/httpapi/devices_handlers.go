package httpapi

import (
	"encoding/json"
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
)

type DevicesHandlers struct {
	cfg        config.Config
	db         *database.MongoDB
	deviceAuth *auth.DeviceAuthenticator
	quotaMu    security.KeyedMutex
}

func NewDevicesHandlers(cfg config.Config, db *database.MongoDB, deviceAuth *auth.DeviceAuthenticator) *DevicesHandlers {
	return &DevicesHandlers{
		cfg:        cfg,
		db:         db,
		deviceAuth: deviceAuth,
	}
}

func (h *DevicesHandlers) ensureProjectOwner(r *http.Request, ownerID, pid string) bool {
	count, err := h.db.DB.Collection(database.ColProjects).CountDocuments(r.Context(), bson.M{
		"_id":      pid,
		"owner_id": ownerID,
	})
	return err == nil && count > 0
}

// HandleList serves GET /api/v1/projects/:pid/devices (never exposes secret_hash).
func (h *DevicesHandlers) HandleList(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	if !h.ensureProjectOwner(r, ownerID, pid) {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}

	cursor, err := h.db.DB.Collection(database.ColDevices).Find(r.Context(), bson.M{
		"project_id": pid,
		"owner_id":   ownerID,
	})
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to list devices", nil)
		return
	}
	var devices []domain.Device
	if err := cursor.All(r.Context(), &devices); err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to decode devices", nil)
		return
	}
	if devices == nil {
		devices = []domain.Device{}
	}
	WriteJSON(w, http.StatusOK, map[string]any{"devices": devices})
}

type createDeviceReq struct {
	Name        string `json:"name"`
	HardwareTag string `json:"hardware_tag"`
}

// HandleCreate serves POST /api/v1/projects/:pid/devices (returns raw jk_dev_... ONCE).
func (h *DevicesHandlers) HandleCreate(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	if !h.ensureProjectOwner(r, ownerID, pid) {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}

	unlock := h.quotaMu.Lock(pid)
	defer unlock()

	if h.cfg.LimitMaxDevicesPerProject > 0 {
		count, err := h.db.DB.Collection(database.ColDevices).CountDocuments(r.Context(), bson.M{"project_id": pid, "owner_id": ownerID})
		if err == nil && count >= int64(h.cfg.LimitMaxDevicesPerProject) {
			WriteError(w, http.StatusForbidden, "QUOTA_EXCEEDED", "Maximum devices per project reached", map[string]any{
				"limit": h.cfg.LimitMaxDevicesPerProject,
			})
			return
		}
	}

	var req createDeviceReq
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "Invalid JSON body", nil)
		return
	}
	name := strings.TrimSpace(req.Name)
	if name == "" || len(name) > 80 {
		WriteError(w, http.StatusBadRequest, "INVALID_NAME", "Device name is required (max 80 chars)", nil)
		return
	}
	hwTag := strings.TrimSpace(req.HardwareTag)
	if hwTag == "" {
		hwTag = "ESP32"
	}

	rawSecret, secretHash, last4, err := domain.NewSecretToken("jk_dev")
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "SECRET_GEN_FAILED", "Failed to generate device secret", nil)
		return
	}

	now := time.Now().UTC()
	dev := domain.Device{
		ID:          domain.NewShortID("dev", 7),
		ProjectID:   pid,
		OwnerID:     ownerID,
		Name:        name,
		HardwareTag: hwTag,
		SecretHash:  secretHash,
		SecretLast4: last4,
		Status:      "offline",
		CreatedAt:   now,
	}

	if _, err := h.db.DB.Collection(database.ColDevices).InsertOne(r.Context(), dev); err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to register device", nil)
		return
	}

	WriteJSON(w, http.StatusCreated, map[string]any{
		"device":        dev,
		"device_secret": rawSecret,
		"quick_connect": map[string]any{
			"mqtt_url":          h.cfg.PublicMQTTURL,
			"telemetry_topic":   "justlynk/" + pid + "/" + dev.ID + "/telemetry",
			"command_topic":     "justlynk/" + pid + "/" + dev.ID + "/command",
			"http_ingest_path":  "/api/v1/ingest/telemetry",
			"ws_device_url":     h.cfg.PublicWSDeviceURL,
		},
	})
}

// HandleRotateSecret serves POST /api/v1/projects/:pid/devices/:did/rotate-secret.
func (h *DevicesHandlers) HandleRotateSecret(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	did := chi.URLParam(r, "did")

	rawSecret, secretHash, last4, err := domain.NewSecretToken("jk_dev")
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "SECRET_GEN_FAILED", "Failed to generate new secret", nil)
		return
	}

	res, err := h.db.DB.Collection(database.ColDevices).UpdateOne(
		r.Context(),
		bson.M{"_id": did, "project_id": pid, "owner_id": ownerID},
		bson.M{"$set": bson.M{"secret_hash": secretHash, "secret_last4": last4}},
	)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to rotate device secret", nil)
		return
	}
	if res.MatchedCount == 0 {
		WriteError(w, http.StatusNotFound, "DEVICE_NOT_FOUND", "Device not found", nil)
		return
	}
	if h.deviceAuth != nil {
		h.deviceAuth.InvalidateDevice(did)
	}
	WriteJSON(w, http.StatusOK, map[string]any{
		"device_id":     did,
		"device_secret": rawSecret,
		"secret_last4":  last4,
	})
}

// HandleDelete serves DELETE /api/v1/projects/:pid/devices/:did.
func (h *DevicesHandlers) HandleDelete(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")
	did := chi.URLParam(r, "did")

	res, err := h.db.DB.Collection(database.ColDevices).DeleteOne(r.Context(), bson.M{
		"_id":        did,
		"project_id": pid,
		"owner_id":   ownerID,
	})
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to delete device", nil)
		return
	}
	if res.DeletedCount == 0 {
		WriteError(w, http.StatusNotFound, "DEVICE_NOT_FOUND", "Device not found", nil)
		return
	}
	if h.deviceAuth != nil {
		h.deviceAuth.InvalidateDevice(did)
	}
	WriteJSON(w, http.StatusOK, map[string]any{"ok": true})
}
