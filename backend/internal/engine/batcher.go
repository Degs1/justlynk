package engine

import (
	"context"
	"log/slog"
	"sync"
	"sync/atomic"
	"time"

	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type varUpdate struct {
	projectID string
	key       string
	value     any
	deviceID  string
	ts        time.Time
}

type deviceTouch struct {
	deviceID string
	protocol string
	ts       time.Time
}

type projectTouch struct {
	projectID string
	ts        time.Time
}

// TelemetryBatcher decouples high-frequency IoT ingest from MongoDB write throughput:
//  1. telemetry_history points are buffered in a bounded channel (at-most-once drop-when-full)
//     and flushed via unordered InsertMany every 250ms or 200 items.
//  2. Variable current_value, device last_seen_at, and project last_telemetry_at updates
//     are coalesced in memory and flushed via BulkWrite every 300ms.
type TelemetryBatcher struct {
	db     *database.MongoDB
	logger *slog.Logger

	historyCh chan domain.TelemetryPoint
	dropped   atomic.Uint64

	mu              sync.Mutex
	pendingVars     map[string]varUpdate
	pendingDevices  map[string]deviceTouch
	pendingProjects map[string]projectTouch

	stopCh chan struct{}
	wg     sync.WaitGroup
}

func NewTelemetryBatcher(db *database.MongoDB, logger *slog.Logger) *TelemetryBatcher {
	if logger == nil {
		logger = slog.Default()
	}
	b := &TelemetryBatcher{
		db:              db,
		logger:          logger,
		historyCh:       make(chan domain.TelemetryPoint, 16384),
		pendingVars:     make(map[string]varUpdate),
		pendingDevices:  make(map[string]deviceTouch),
		pendingProjects: make(map[string]projectTouch),
		stopCh:          make(chan struct{}),
	}
	b.wg.Add(2)
	go b.historyLoop()
	go b.stateLoop()
	return b
}

// EnqueueHistory queues a Time Series telemetry point without blocking the caller.
func (b *TelemetryBatcher) EnqueueHistory(pt domain.TelemetryPoint) {
	select {
	case b.historyCh <- pt:
	default:
		n := b.dropped.Add(1)
		if n%100 == 1 {
			b.logger.Warn("telemetry_history_buffer_full_dropping", "dropped_total", n)
		}
	}
}

// CoalesceState stages variable, device, and project timestamp updates for BulkWrite.
func (b *TelemetryBatcher) CoalesceState(projectID, deviceID, protocol, varKey string, value any, ts time.Time) {
	b.mu.Lock()
	defer b.mu.Unlock()
	if varKey != "" {
		b.pendingVars[projectID+":"+varKey] = varUpdate{
			projectID: projectID,
			key:       varKey,
			value:     value,
			deviceID:  deviceID,
			ts:        ts,
		}
	}
	if deviceID != "" {
		b.pendingDevices[deviceID] = deviceTouch{
			deviceID: deviceID,
			protocol: protocol,
			ts:       ts,
		}
	}
	if projectID != "" {
		b.pendingProjects[projectID] = projectTouch{
			projectID: projectID,
			ts:        ts,
		}
	}
}

func (b *TelemetryBatcher) DroppedPoints() uint64 {
	return b.dropped.Load()
}

// Stop signals background loops to exit and flushes all buffered writes within ctx.
func (b *TelemetryBatcher) Stop(ctx context.Context) {
	close(b.stopCh)
	done := make(chan struct{})
	go func() {
		b.wg.Wait()
		close(done)
	}()
	select {
	case <-done:
	case <-ctx.Done():
		b.logger.Warn("telemetry_batcher_stop_timed_out")
	}
}

func (b *TelemetryBatcher) historyLoop() {
	defer b.wg.Done()
	ticker := time.NewTicker(200 * time.Millisecond)
	defer ticker.Stop()

	const maxBatch = 500
	batch := make([]any, 0, maxBatch)

	flush := func() {
		if len(batch) == 0 {
			return
		}
		if b.db != nil {
			fctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
			opts := options.InsertMany().SetOrdered(false)
			if _, err := b.db.DB.Collection(database.ColTelemetryHistory).InsertMany(fctx, batch, opts); err != nil {
				b.logger.Warn("telemetry_history_insert_many_error", "batch_size", len(batch), "err", err)
			}
			cancel()
		}
		batch = batch[:0]
	}

	for {
		select {
		case pt := <-b.historyCh:
			batch = append(batch, pt)
			if len(batch) >= maxBatch {
				flush()
			}
		case <-ticker.C:
			flush()
		case <-b.stopCh:
			for {
				select {
				case pt := <-b.historyCh:
					batch = append(batch, pt)
					if len(batch) >= maxBatch {
						flush()
					}
				default:
					flush()
					return
				}
			}
		}
	}
}

func (b *TelemetryBatcher) stateLoop() {
	defer b.wg.Done()
	ticker := time.NewTicker(300 * time.Millisecond)
	defer ticker.Stop()

	for {
		select {
		case <-ticker.C:
			b.flushState()
		case <-b.stopCh:
			b.flushState()
			return
		}
	}
}

func (b *TelemetryBatcher) flushState() {
	b.mu.Lock()
	if len(b.pendingVars) == 0 && len(b.pendingDevices) == 0 && len(b.pendingProjects) == 0 {
		b.mu.Unlock()
		return
	}
	vars := b.pendingVars
	devices := b.pendingDevices
	projects := b.pendingProjects
	b.pendingVars = make(map[string]varUpdate)
	b.pendingDevices = make(map[string]deviceTouch)
	b.pendingProjects = make(map[string]projectTouch)
	b.mu.Unlock()

	if b.db == nil {
		return
	}

	fctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()

	if len(vars) > 0 {
		models := make([]mongo.WriteModel, 0, len(vars))
		for _, v := range vars {
			m := mongo.NewUpdateOneModel().
				SetFilter(bson.M{"project_id": v.projectID, "identifier": v.key}).
				SetUpdate(bson.M{
					"$set": bson.M{
						"current_value":   v.value,
						"last_updated_by": v.deviceID,
						"updated_at":      v.ts,
					},
				})
			models = append(models, m)
		}
		if _, err := b.db.DB.Collection(database.ColVariables).BulkWrite(fctx, models, options.BulkWrite().SetOrdered(false)); err != nil {
			b.logger.Warn("variables_bulk_write_error", "count", len(models), "err", err)
		}
	}

	if len(devices) > 0 {
		models := make([]mongo.WriteModel, 0, len(devices))
		for _, d := range devices {
			m := mongo.NewUpdateOneModel().
				SetFilter(bson.M{"_id": d.deviceID}).
				SetUpdate(bson.M{
					"$set": bson.M{
						"status":          "online",
						"active_protocol": d.protocol,
						"last_seen_at":    d.ts,
					},
				})
			models = append(models, m)
		}
		if _, err := b.db.DB.Collection(database.ColDevices).BulkWrite(fctx, models, options.BulkWrite().SetOrdered(false)); err != nil {
			b.logger.Warn("devices_bulk_write_error", "count", len(models), "err", err)
		}
	}

	if len(projects) > 0 {
		models := make([]mongo.WriteModel, 0, len(projects))
		for _, p := range projects {
			m := mongo.NewUpdateOneModel().
				SetFilter(bson.M{"_id": p.projectID}).
				SetUpdate(bson.M{
					"$set": bson.M{
						"last_telemetry_at": p.ts,
						"updated_at":        p.ts,
					},
				})
			models = append(models, m)
		}
		if _, err := b.db.DB.Collection(database.ColProjects).BulkWrite(fctx, models, options.BulkWrite().SetOrdered(false)); err != nil {
			b.logger.Warn("projects_bulk_write_error", "count", len(models), "err", err)
		}
	}
}
