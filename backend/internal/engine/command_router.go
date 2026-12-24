package engine

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"sync"
	"time"

	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"github.com/justlynk/backend/internal/realtime"
	"github.com/justlynk/backend/internal/security"
	"go.mongodb.org/mongo-driver/v2/bson"
)

var (
	ErrDeviceOffline     = errors.New("target device is currently offline")
	ErrVariableNotFound  = errors.New("variable not found")
	ErrCommandDisallowed = errors.New("variable is telemetry_only and cannot receive commands")
)

const (
	maxPendingCommandsPerDevice = 32
	pendingCommandTTL           = 5 * time.Minute
)

type queuedCommand struct {
	cmd       domain.DeviceCommand
	expiresAt time.Time
}

// DeliveryHook pushes a command immediately to a live device adapter (e.g. MQTT or WS).
type DeliveryHook func(projectID, deviceID string, cmd domain.DeviceCommand) error

// CommandRouter decouples command dispatch from specific device protocols (http, mqtt, ws).
type CommandRouter struct {
	db     *database.MongoDB
	hub    *realtime.Hub
	logger *slog.Logger

	mu      sync.Mutex
	pending map[string][]queuedCommand
	hooks   map[string]DeliveryHook
}

func NewCommandRouter(db *database.MongoDB, hub *realtime.Hub, logger *slog.Logger) *CommandRouter {
	if logger == nil {
		logger = slog.Default()
	}
	return &CommandRouter{
		db:      db,
		hub:     hub,
		logger:  logger,
		pending: make(map[string][]queuedCommand),
		hooks:   make(map[string]DeliveryHook),
	}
}

func (r *CommandRouter) RegisterDeliveryHook(protocol string, fn DeliveryHook) {
	r.mu.Lock()
	r.hooks[protocol] = fn
	r.mu.Unlock()
}

// EnqueueForDevice appends a command into the bounded in-memory HTTP piggyback queue.
func (r *CommandRouter) EnqueueForDevice(deviceID string, cmd domain.DeviceCommand) {
	now := time.Now().UTC()
	r.mu.Lock()
	defer r.mu.Unlock()

	existing := r.pending[deviceID]
	kept := existing[:0]
	for _, qc := range existing {
		if qc.expiresAt.After(now) {
			kept = append(kept, qc)
		}
	}
	kept = append(kept, queuedCommand{
		cmd:       cmd,
		expiresAt: now.Add(pendingCommandTTL),
	})
	if len(kept) > maxPendingCommandsPerDevice {
		kept = kept[len(kept)-maxPendingCommandsPerDevice:]
	}
	r.pending[deviceID] = kept
}

// DrainPendingCommands atomically removes and returns unexpired commands for deviceID.
func (r *CommandRouter) DrainPendingCommands(deviceID string) []domain.DeviceCommand {
	now := time.Now().UTC()
	r.mu.Lock()
	defer r.mu.Unlock()

	existing := r.pending[deviceID]
	if len(existing) == 0 {
		return nil
	}
	out := make([]domain.DeviceCommand, 0, len(existing))
	for _, qc := range existing {
		if qc.expiresAt.After(now) {
			out = append(out, qc.cmd)
		}
	}
	delete(r.pending, deviceID)
	return out
}

// DispatchCommand validates ownership, variable access_mode, and online device availability,
// routes the command to active protocol adapters, updates variable state, logs event, and broadcasts.
func (r *CommandRouter) DispatchCommand(ctx context.Context, ownerID, projectID, variableKey string, rawValue any) (domain.DeviceCommand, error) {
	var zero domain.DeviceCommand
	if r.db == nil {
		return zero, errors.New("database not initialized")
	}

	var variable domain.Variable
	if err := r.db.DB.Collection(database.ColVariables).FindOne(ctx, bson.M{
		"project_id": projectID,
		"owner_id":   ownerID,
		"identifier": variableKey,
	}).Decode(&variable); err != nil {
		return zero, ErrVariableNotFound
	}
	if variable.AccessMode == "telemetry_only" {
		return zero, ErrCommandDisallowed
	}

	coerced, err := security.CoerceVariableValue(variable.DataType, rawValue)
	if err != nil {
		return zero, fmt.Errorf("invalid command value: %w", err)
	}

	// Check online devices belonging to this project & owner.
	cursor, err := r.db.DB.Collection(database.ColDevices).Find(ctx, bson.M{
		"project_id": projectID,
		"owner_id":   ownerID,
		"status":     "online",
	})
	if err != nil {
		return zero, err
	}
	var onlineDevices []domain.Device
	if err := cursor.All(ctx, &onlineDevices); err != nil {
		return zero, err
	}
	if len(onlineDevices) == 0 {
		return zero, ErrDeviceOffline
	}

	cmd := domain.DeviceCommand{
		CmdID:    domain.NewShortID("c", 6),
		Variable: variableKey,
		Value:    coerced,
	}

	r.mu.Lock()
	hooksCopy := make(map[string]DeliveryHook, len(r.hooks))
	for k, v := range r.hooks {
		hooksCopy[k] = v
	}
	r.mu.Unlock()

	for _, dev := range onlineDevices {
		proto := "http"
		if dev.ActiveProtocol != nil && *dev.ActiveProtocol != "" {
			proto = *dev.ActiveProtocol
		}
		if hook, ok := hooksCopy[proto]; ok {
			if err := hook(projectID, dev.ID, cmd); err != nil {
				r.logger.Warn("live_command_hook_failed_fallback_queue", "device_id", dev.ID, "protocol", proto, "err", err)
				r.EnqueueForDevice(dev.ID, cmd)
			}
			continue
		}
		r.EnqueueForDevice(dev.ID, cmd)
	}

	now := time.Now().UTC()
	_, _ = r.db.DB.Collection(database.ColVariables).UpdateOne(
		ctx,
		bson.M{"_id": variable.ID},
		bson.M{"$set": bson.M{"current_value": coerced, "last_updated_by": ownerID, "updated_at": now}},
	)

	evt := domain.EventLog{
		ID:         domain.NewULID("evt"),
		ProjectID:  projectID,
		Type:       "command",
		SourceType: "user",
		SourceName: "Dashboard",
		Message:    fmt.Sprintf("%s -> %v", variableKey, coerced),
		Payload:    map[string]any{"cmd_id": cmd.CmdID, "variable": variableKey, "value": coerced},
		TS:         now,
	}
	_, _ = r.db.DB.Collection(database.ColEventLogs).InsertOne(ctx, evt)

	if r.hub != nil {
		r.hub.BroadcastProject(projectID, map[string]any{
			"type":       "var_update",
			"project_id": projectID,
			"variable":   variableKey,
			"value":      coerced,
			"device_id":  ownerID,
			"ts":         now.Format(time.RFC3339),
		})
		r.hub.BroadcastProject(projectID, map[string]any{
			"type": "event_log",
			"event": map[string]any{
				"id":          evt.ID,
				"project_id":  projectID,
				"type":        evt.Type,
				"source_name": evt.SourceName,
				"message":     evt.Message,
				"ts":          evt.TS.Format(time.RFC3339),
			},
		})
	}
	return cmd, nil
}
