package engine

import (
	"context"
	"log/slog"
	"sync"
	"time"

	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"github.com/justlynk/backend/internal/realtime"
	"github.com/justlynk/backend/internal/security"
	"go.mongodb.org/mongo-driver/v2/bson"
)

const (
	varSchemaCacheTTL = 15 * time.Second
	maxCachedProjects = 5000
)

type cachedVarSchema struct {
	vars      map[string]domain.Variable
	expiresAt time.Time
}

// TelemetryEngine processes unified InternalTelemetry frames from any protocol adapter
// (mqtt, http, ws), validates types via an in-memory per-project schema cache,
// batches DB writes, and broadcasts live updates.
type TelemetryEngine struct {
	db        *database.MongoDB
	batcher   *TelemetryBatcher
	hub       *realtime.Hub
	logger    *slog.Logger
	evaluator func(projectID, varKey string, value any)

	schemaMu    sync.RWMutex
	schemaCache map[string]cachedVarSchema
}

// SetEvaluator registers an asynchronous callback invoked for each accepted variable update.
func (e *TelemetryEngine) SetEvaluator(fn func(projectID, varKey string, value any)) {
	e.evaluator = fn
}

func NewTelemetryEngine(db *database.MongoDB, batcher *TelemetryBatcher, hub *realtime.Hub, logger *slog.Logger) *TelemetryEngine {
	if logger == nil {
		logger = slog.Default()
	}
	return &TelemetryEngine{
		db:          db,
		batcher:     batcher,
		hub:         hub,
		logger:      logger,
		schemaCache: make(map[string]cachedVarSchema),
	}
}

// InvalidateProject evicts cached variable schemas for projectID after variable CRUD changes.
func (e *TelemetryEngine) InvalidateProject(projectID string) {
	if e == nil || projectID == "" {
		return
	}
	e.schemaMu.Lock()
	delete(e.schemaCache, projectID)
	e.schemaMu.Unlock()
}

func (e *TelemetryEngine) loadProjectVars(ctx context.Context, projectID string) (map[string]domain.Variable, error) {
	now := time.Now()
	e.schemaMu.RLock()
	entry, ok := e.schemaCache[projectID]
	e.schemaMu.RUnlock()
	if ok && now.Before(entry.expiresAt) {
		return entry.vars, nil
	}

	cursor, err := e.db.DB.Collection(database.ColVariables).Find(ctx, bson.M{
		"project_id": projectID,
	})
	if err != nil {
		return nil, err
	}
	var vars []domain.Variable
	if err := cursor.All(ctx, &vars); err != nil {
		return nil, err
	}
	byKey := make(map[string]domain.Variable, len(vars))
	for _, v := range vars {
		byKey[v.Identifier] = v
	}

	e.schemaMu.Lock()
	if len(e.schemaCache) >= maxCachedProjects {
		for k, v := range e.schemaCache {
			if now.After(v.expiresAt) {
				delete(e.schemaCache, k)
			}
		}
	}
	if len(e.schemaCache) < maxCachedProjects {
		e.schemaCache[projectID] = cachedVarSchema{
			vars:      byKey,
			expiresAt: now.Add(varSchemaCacheTTL),
		}
	}
	e.schemaMu.Unlock()
	return byKey, nil
}

// Ingest processes a normalized device telemetry packet and returns count of accepted variables.
func (e *TelemetryEngine) Ingest(ctx context.Context, msg domain.InternalTelemetry) (int, error) {
	if msg.Timestamp.IsZero() {
		msg.Timestamp = time.Now().UTC()
	}
	if len(msg.Values) == 0 {
		e.batcher.CoalesceState(msg.ProjectID, msg.DeviceID, msg.Protocol, "", nil, msg.Timestamp)
		return 0, nil
	}

	byKey, err := e.loadProjectVars(ctx, msg.ProjectID)
	if err != nil {
		return 0, err
	}

	accepted := 0
	for k, raw := range msg.Values {
		v, ok := byKey[k]
		if !ok || v.AccessMode == "command_only" {
			continue
		}
		coerced, err := security.CoerceVariableValue(v.DataType, raw)
		if err != nil {
			continue
		}
		accepted++

		e.batcher.EnqueueHistory(domain.TelemetryPoint{
			TS: msg.Timestamp,
			Meta: domain.TelemetryMeta{
				ProjectID:   msg.ProjectID,
				DeviceID:    msg.DeviceID,
				VariableKey: k,
				Protocol:    msg.Protocol,
			},
			Value: coerced,
		})
		e.batcher.CoalesceState(msg.ProjectID, msg.DeviceID, msg.Protocol, k, coerced, msg.Timestamp)

		if e.evaluator != nil {
			e.evaluator(msg.ProjectID, k, coerced)
		}

		if e.hub != nil {
			e.hub.BroadcastProject(msg.ProjectID, map[string]any{
				"type":       "var_update",
				"project_id": msg.ProjectID,
				"variable":   k,
				"value":      coerced,
				"device_id":  msg.DeviceID,
				"ts":         msg.Timestamp.Format(time.RFC3339),
			})
		}
	}

	// Touch device online heartbeat even if values map had only unknown keys.
	if accepted == 0 {
		e.batcher.CoalesceState(msg.ProjectID, msg.DeviceID, msg.Protocol, "", nil, msg.Timestamp)
	}
	return accepted, nil
}
