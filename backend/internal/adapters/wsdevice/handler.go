package wsdevice

import (
	"context"
	"encoding/json"
	"errors"
	"log/slog"
	"net/http"
	"sync"
	"time"

	"github.com/coder/websocket"
	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/domain"
	"github.com/justlynk/backend/internal/engine"
	"github.com/justlynk/backend/internal/security"
)

var ErrDeviceNotConnected = errors.New("device is not connected on websocket")

type deviceConn struct {
	deviceID  string
	projectID string
	send      chan []byte
	cancel    context.CancelFunc
}

// Handler manages `/ws/device` persistent bidirectional device connections.
type Handler struct {
	deviceAuth      *auth.DeviceAuthenticator
	telemetry       *engine.TelemetryEngine
	limiter         *security.Limiter
	authFailLimiter *security.Limiter
	allowedOrigins  []string
	logger          *slog.Logger

	mu    sync.RWMutex
	conns map[string]*deviceConn
}

func NewHandler(
	deviceAuth *auth.DeviceAuthenticator,
	telemetry *engine.TelemetryEngine,
	limiter *security.Limiter,
	logger *slog.Logger,
) *Handler {
	if logger == nil {
		logger = slog.Default()
	}
	return &Handler{
		deviceAuth: deviceAuth,
		telemetry:  telemetry,
		limiter:    limiter,
		logger:     logger,
		conns:      make(map[string]*deviceConn),
	}
}

func (h *Handler) SetAllowedOrigins(origins []string) {
	h.mu.Lock()
	h.allowedOrigins = origins
	h.mu.Unlock()
}

func (h *Handler) SetAuthFailLimiter(lim *security.Limiter) {
	h.mu.Lock()
	h.authFailLimiter = lim
	h.mu.Unlock()
}

// DisconnectDevice immediately closes any active WebSocket session for deviceID.
func (h *Handler) DisconnectDevice(deviceID string) {
	h.mu.Lock()
	dc := h.conns[deviceID]
	delete(h.conns, deviceID)
	h.mu.Unlock()
	if dc != nil {
		dc.cancel()
	}
}

// DisconnectProject immediately closes all active WebSocket sessions belonging to projectID.
func (h *Handler) DisconnectProject(projectID string) {
	var toClose []*deviceConn
	h.mu.Lock()
	for id, dc := range h.conns {
		if dc.projectID == projectID {
			toClose = append(toClose, dc)
			delete(h.conns, id)
		}
	}
	h.mu.Unlock()
	for _, dc := range toClose {
		dc.cancel()
	}
}

// ServeWS handles `GET /ws/device` with X-Device-ID & X-Device-Secret handshake headers.
func (h *Handler) ServeWS(w http.ResponseWriter, r *http.Request) {
	h.mu.RLock()
	origins := h.allowedOrigins
	failLim := h.authFailLimiter
	h.mu.RUnlock()

	if !security.ValidateWSOrigin(r, origins) {
		http.Error(w, "origin not allowed", http.StatusForbidden)
		return
	}

	deviceID := r.Header.Get("X-Device-ID")
	secret := r.Header.Get("X-Device-Secret")
	dev, err := h.deviceAuth.Authenticate(r.Context(), deviceID, secret, "ws")
	if err != nil {
		if failLim != nil && !failLim.Allow("wsfail:"+security.ClientIP(r)) {
			http.Error(w, "too many failed authentication attempts", http.StatusTooManyRequests)
			return
		}
		if errors.Is(err, auth.ErrProtocolDisabled) {
			http.Error(w, "ws protocol disabled for project", http.StatusForbidden)
			return
		}
		http.Error(w, "invalid device credentials", http.StatusUnauthorized)
		return
	}

	conn, err := websocket.Accept(w, r, &websocket.AcceptOptions{
		InsecureSkipVerify: true, // Origin explicitly validated above.
	})
	if err != nil {
		return
	}
	conn.SetReadLimit(16 * 1024)

	ctx, cancel := context.WithCancel(r.Context())
	dc := &deviceConn{
		deviceID:  dev.DeviceID,
		projectID: dev.ProjectID,
		send:      make(chan []byte, 32),
		cancel:    cancel,
	}

	// Replace any stale socket for the same deviceID.
	h.mu.Lock()
	if prev := h.conns[dev.DeviceID]; prev != nil {
		prev.cancel()
	}
	h.conns[dev.DeviceID] = dc
	h.mu.Unlock()

	defer func() {
		cancel()
		h.mu.Lock()
		if h.conns[dev.DeviceID] == dc {
			delete(h.conns, dev.DeviceID)
		}
		h.mu.Unlock()
		_ = conn.Close(websocket.StatusNormalClosure, "bye")
	}()

	go h.writePump(ctx, conn, dc)
	h.readPump(ctx, conn, dev)
}

func (h *Handler) writePump(ctx context.Context, conn *websocket.Conn, dc *deviceConn) {
	defer dc.cancel()
	ping := time.NewTicker(30 * time.Second)
	defer ping.Stop()

	for {
		select {
		case <-ctx.Done():
			return
		case data := <-dc.send:
			wctx, wcancel := context.WithTimeout(ctx, 5*time.Second)
			err := conn.Write(wctx, websocket.MessageText, data)
			wcancel()
			if err != nil {
				return
			}
		case <-ping.C:
			pctx, pcancel := context.WithTimeout(ctx, 5*time.Second)
			err := conn.Ping(pctx)
			pcancel()
			if err != nil {
				return
			}
		}
	}
}

type wsDeviceFrame struct {
	Type   string         `json:"type"`
	Values map[string]any `json:"values"`
}

func (h *Handler) readPump(ctx context.Context, conn *websocket.Conn, dev *auth.CachedDevice) {
	for {
		_, data, err := conn.Read(ctx)
		if err != nil {
			return
		}
		if h.limiter != nil && !h.limiter.Allow("dev:"+dev.DeviceID) {
			continue
		}
		var frame wsDeviceFrame
		if err := json.Unmarshal(data, &frame); err != nil {
			continue
		}
		if frame.Type != "telemetry" && len(frame.Values) == 0 {
			continue
		}
		if len(frame.Values) > 64 {
			continue
		}
		_, _ = h.telemetry.Ingest(ctx, domain.InternalTelemetry{
			ProjectID: dev.ProjectID,
			DeviceID:  dev.DeviceID,
			Protocol:  "ws",
			Values:    frame.Values,
			Timestamp: time.Now().UTC(),
		})
	}
}

// SendCommand pushes a command frame to a live `/ws/device` socket non-blockingly.
func (h *Handler) SendCommand(_ string, deviceID string, cmd domain.DeviceCommand) error {
	h.mu.RLock()
	dc := h.conns[deviceID]
	h.mu.RUnlock()
	if dc == nil {
		return ErrDeviceNotConnected
	}
	payload, err := json.Marshal(map[string]any{
		"type":     "command",
		"cmd_id":   cmd.CmdID,
		"variable": cmd.Variable,
		"value":    cmd.Value,
	})
	if err != nil {
		return err
	}
	select {
	case dc.send <- payload:
		return nil
	default:
		return errors.New("device command queue full")
	}
}
