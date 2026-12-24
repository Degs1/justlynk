package httpingest

import (
	"encoding/json"
	"errors"
	"net/http"
	"time"

	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/domain"
	"github.com/justlynk/backend/internal/engine"
	"github.com/justlynk/backend/internal/security"
)

type Handler struct {
	deviceAuth      *auth.DeviceAuthenticator
	telemetry       *engine.TelemetryEngine
	commands        *engine.CommandRouter
	limiter         *security.Limiter
	authFailLimiter *security.Limiter
}

func NewHandler(
	deviceAuth *auth.DeviceAuthenticator,
	telemetry *engine.TelemetryEngine,
	commands *engine.CommandRouter,
	perDeviceLimiter *security.Limiter,
) *Handler {
	return &Handler{
		deviceAuth: deviceAuth,
		telemetry:  telemetry,
		commands:   commands,
		limiter:    perDeviceLimiter,
	}
}

func (h *Handler) SetAuthFailLimiter(lim *security.Limiter) {
	h.authFailLimiter = lim
}

type ingestRequest struct {
	Values map[string]any `json:"values"`
}

// HandleTelemetry serves POST /api/v1/ingest/telemetry (HTTP Protocol Adapter).
func (h *Handler) HandleTelemetry(w http.ResponseWriter, r *http.Request) {
	deviceID := r.Header.Get("X-Device-ID")
	secret := r.Header.Get("X-Device-Secret")

	dev, err := h.deviceAuth.Authenticate(r.Context(), deviceID, secret, "http")
	if err != nil {
		if h.authFailLimiter != nil && !h.authFailLimiter.Allow("httpfail:"+security.ClientIP(r)) {
			w.Header().Set("Retry-After", "10")
			writeErr(w, http.StatusTooManyRequests, "RATE_LIMITED", "Too many failed authentication attempts")
			return
		}
		if errors.Is(err, auth.ErrProtocolDisabled) {
			writeErr(w, http.StatusForbidden, "PROTOCOL_DISABLED", "HTTP ingest is disabled for this project")
			return
		}
		writeErr(w, http.StatusUnauthorized, "INVALID_DEVICE_CREDENTIALS", "Invalid X-Device-ID or X-Device-Secret")
		return
	}

	if h.limiter != nil && !h.limiter.Allow("dev:"+dev.DeviceID) {
		w.Header().Set("Retry-After", "1")
		writeErr(w, http.StatusTooManyRequests, "RATE_LIMITED", "Device telemetry rate limit exceeded")
		return
	}

	var req ingestRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeErr(w, http.StatusBadRequest, "INVALID_JSON", "Invalid telemetry JSON body")
		return
	}
	if len(req.Values) > 64 {
		writeErr(w, http.StatusBadRequest, "TOO_MANY_FIELDS", "Maximum 64 variable values per telemetry packet")
		return
	}

	accepted, err := h.telemetry.Ingest(r.Context(), domain.InternalTelemetry{
		ProjectID: dev.ProjectID,
		DeviceID:  dev.DeviceID,
		Protocol:  "http",
		Values:    req.Values,
		Timestamp: time.Now().UTC(),
	})
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "INGEST_FAILED", "Failed to process telemetry")
		return
	}

	pending := h.commands.DrainPendingCommands(dev.DeviceID)
	if pending == nil {
		pending = []domain.DeviceCommand{}
	}

	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(http.StatusOK)
	_ = json.NewEncoder(w).Encode(map[string]any{
		"ok":       true,
		"accepted": accepted,
		"commands": pending,
	})
}

func writeErr(w http.ResponseWriter, status int, code, msg string) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(map[string]any{
		"error": map[string]any{
			"code":    code,
			"message": msg,
			"details": map[string]any{},
		},
	})
}
