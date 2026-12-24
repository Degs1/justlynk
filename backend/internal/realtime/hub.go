package realtime

import (
	"context"
	"encoding/json"
	"log/slog"
	"net/http"
	"sync"
	"sync/atomic"
	"time"

	"github.com/coder/websocket"
	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/security"
)

const (
	defaultMaxWSConnsPerUser = 16
	wsMsgRatePerSec          = 20.0
	wsMsgBurst               = 40
)

// ProjectOwnerChecker verifies that userID owns projectID before allowing WebSocket subscribe.
type ProjectOwnerChecker func(ctx context.Context, userID, projectID string) bool

// WSCommandHandler routes fast commands received over `/ws/app`.
type WSCommandHandler func(ctx context.Context, userID, projectID, variableKey string, value any) error

type client struct {
	userID   string
	conn     *websocket.Conn
	send     chan []byte
	projects map[string]bool
	limiter  *security.Limiter
}

// Hub manages project-scoped `/ws/app` WebSocket connections with bounded per-client
// send queues, per-user connection caps, Origin validation, and inbound message rate limits.
type Hub struct {
	jwtSvc          *auth.JWTService
	logger          *slog.Logger
	checkOwner      ProjectOwnerChecker
	onCommand       WSCommandHandler
	allowedOrigins  []string
	maxConnsPerUser int

	mu        sync.RWMutex
	projects  map[string]map[*client]bool
	userConns map[string]int
	dropped   atomic.Uint64
}

func NewHub(jwtSvc *auth.JWTService, logger *slog.Logger) *Hub {
	if logger == nil {
		logger = slog.Default()
	}
	return &Hub{
		jwtSvc:          jwtSvc,
		logger:          logger,
		maxConnsPerUser: defaultMaxWSConnsPerUser,
		projects:        make(map[string]map[*client]bool),
		userConns:       make(map[string]int),
	}
}

func (h *Hub) SetOwnerChecker(fn ProjectOwnerChecker) {
	h.checkOwner = fn
}

func (h *Hub) SetCommandHandler(fn WSCommandHandler) {
	h.onCommand = fn
}

func (h *Hub) SetAllowedOrigins(origins []string) {
	h.mu.Lock()
	h.allowedOrigins = origins
	h.mu.Unlock()
}

func (h *Hub) SetMaxConnsPerUser(max int) {
	if max <= 0 {
		return
	}
	h.mu.Lock()
	h.maxConnsPerUser = max
	h.mu.Unlock()
}

// BroadcastProject sends a JSON payload to all clients subscribed to projectID without blocking.
func (h *Hub) BroadcastProject(projectID string, msg any) {
	data, err := json.Marshal(msg)
	if err != nil {
		return
	}
	h.mu.RLock()
	subs := h.projects[projectID]
	if len(subs) == 0 {
		h.mu.RUnlock()
		return
	}
	targets := make([]*client, 0, len(subs))
	for c := range subs {
		targets = append(targets, c)
	}
	h.mu.RUnlock()

	for _, c := range targets {
		select {
		case c.send <- data:
		default:
			h.dropped.Add(1)
		}
	}
}

// DroppedFrames exposes total dropped messages caused by slow mobile clients.
func (h *Hub) DroppedFrames() uint64 {
	return h.dropped.Load()
}

// ServeWS handles `GET /ws/app?token=<access_token>`.
func (h *Hub) ServeWS(w http.ResponseWriter, r *http.Request) {
	h.mu.RLock()
	origins := h.allowedOrigins
	maxPerUser := h.maxConnsPerUser
	h.mu.RUnlock()

	if !security.ValidateWSOrigin(r, origins) {
		http.Error(w, "origin not allowed", http.StatusForbidden)
		return
	}

	token := r.URL.Query().Get("token")
	if token == "" {
		http.Error(w, "missing token query param", http.StatusUnauthorized)
		return
	}
	claims, err := h.jwtSvc.VerifyAccessToken(token)
	if err != nil {
		http.Error(w, "invalid token", http.StatusUnauthorized)
		return
	}

	// Atomically reserve a per-user connection slot before upgrading.
	h.mu.Lock()
	if h.userConns[claims.UserID] >= maxPerUser {
		h.mu.Unlock()
		http.Error(w, "too many concurrent websocket connections", http.StatusTooManyRequests)
		return
	}
	h.userConns[claims.UserID]++
	h.mu.Unlock()

	conn, err := websocket.Accept(w, r, &websocket.AcceptOptions{
		InsecureSkipVerify: true, // Origin already validated by security.ValidateWSOrigin above.
	})
	if err != nil {
		h.releaseUserSlot(claims.UserID)
		return
	}
	conn.SetReadLimit(16 * 1024)

	c := &client{
		userID:   claims.UserID,
		conn:     conn,
		send:     make(chan []byte, 64),
		projects: make(map[string]bool),
		limiter:  security.NewLimiter(wsMsgRatePerSec, wsMsgBurst, 2*time.Minute),
	}
	defer h.removeClient(c)
	defer conn.Close(websocket.StatusNormalClosure, "bye")

	ctx, cancel := context.WithCancel(r.Context())
	defer cancel()

	go h.writePump(ctx, c, cancel)
	h.readPump(ctx, c)
}

func (h *Hub) releaseUserSlot(userID string) {
	h.mu.Lock()
	if n := h.userConns[userID]; n <= 1 {
		delete(h.userConns, userID)
	} else {
		h.userConns[userID] = n - 1
	}
	h.mu.Unlock()
}

func (h *Hub) writePump(ctx context.Context, c *client, cancel context.CancelFunc) {
	defer cancel()
	pingTicker := time.NewTicker(30 * time.Second)
	defer pingTicker.Stop()

	for {
		select {
		case <-ctx.Done():
			return
		case data := <-c.send:
			wctx, wcancel := context.WithTimeout(ctx, 5*time.Second)
			err := c.conn.Write(wctx, websocket.MessageText, data)
			wcancel()
			if err != nil {
				return
			}
		case <-pingTicker.C:
			pctx, pcancel := context.WithTimeout(ctx, 5*time.Second)
			err := c.conn.Ping(pctx)
			pcancel()
			if err != nil {
				return
			}
		}
	}
}

type wsClientFrame struct {
	Type      string   `json:"type"`
	ReqID     string   `json:"req_id"`
	ProjectID string   `json:"project_id"`
	Variable  string   `json:"variable"`
	Value     any      `json:"value"`
	Channels  []string `json:"channels"`
}

func (h *Hub) readPump(ctx context.Context, c *client) {
	for {
		_, data, err := c.conn.Read(ctx)
		if err != nil {
			return
		}
		if c.limiter != nil && !c.limiter.Allow("ws") {
			h.sendOne(c, map[string]any{
				"type":    "error",
				"code":    "RATE_LIMITED",
				"message": "WebSocket message rate limit exceeded",
			})
			continue
		}
		var frame wsClientFrame
		if err := json.Unmarshal(data, &frame); err != nil {
			continue
		}
		switch frame.Type {
		case "subscribe":
			if frame.ProjectID == "" {
				continue
			}
			if h.checkOwner != nil && !h.checkOwner(ctx, c.userID, frame.ProjectID) {
				h.sendOne(c, map[string]any{
					"type":    "error",
					"code":    "FORBIDDEN",
					"message": "Project access denied",
				})
				continue
			}
			h.subscribe(c, frame.ProjectID)
			h.sendOne(c, map[string]any{
				"type":       "subscribed",
				"project_id": frame.ProjectID,
			})

		case "command":
			if h.onCommand == nil || frame.ProjectID == "" || frame.Variable == "" {
				h.sendOne(c, map[string]any{
					"type":   "cmd_ack",
					"req_id": frame.ReqID,
					"status": "failed",
				})
				continue
			}
			err := h.onCommand(ctx, c.userID, frame.ProjectID, frame.Variable, frame.Value)
			status := "delivered"
			if err != nil {
				status = "failed"
			}
			h.sendOne(c, map[string]any{
				"type":   "cmd_ack",
				"req_id": frame.ReqID,
				"status": status,
			})
		}
	}
}

func (h *Hub) sendOne(c *client, msg any) {
	data, err := json.Marshal(msg)
	if err != nil {
		return
	}
	select {
	case c.send <- data:
	default:
		h.dropped.Add(1)
	}
}

func (h *Hub) subscribe(c *client, projectID string) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if _, ok := h.projects[projectID]; !ok {
		h.projects[projectID] = make(map[*client]bool)
	}
	h.projects[projectID][c] = true
	c.projects[projectID] = true
}

func (h *Hub) removeClient(c *client) {
	h.mu.Lock()
	for pid := range c.projects {
		if subs, ok := h.projects[pid]; ok {
			delete(subs, c)
			if len(subs) == 0 {
				delete(h.projects, pid)
			}
		}
	}
	c.projects = nil
	if n := h.userConns[c.userID]; n <= 1 {
		delete(h.userConns, c.userID)
	} else {
		h.userConns[c.userID] = n - 1
	}
	h.mu.Unlock()
}
