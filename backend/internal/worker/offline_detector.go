package worker

import (
	"context"
	"fmt"
	"log/slog"
	"time"

	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"github.com/justlynk/backend/internal/realtime"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

// OfflineDetector periodically scans online devices and marks those that missed
// their project's `offline_timeout_sec` as offline.
type OfflineDetector struct {
	db        *database.MongoDB
	hub       *realtime.Hub
	logger    *slog.Logger
	interval  time.Duration
	onOffline func(projectID, deviceID string)
}

// SetOnOffline registers an optional callback invoked for each device marked offline.
func (w *OfflineDetector) SetOnOffline(fn func(projectID, deviceID string)) {
	w.onOffline = fn
}

func NewOfflineDetector(db *database.MongoDB, hub *realtime.Hub, logger *slog.Logger, interval time.Duration) *OfflineDetector {
	if logger == nil {
		logger = slog.Default()
	}
	if interval <= 0 {
		interval = 15 * time.Second
	}
	return &OfflineDetector{
		db:       db,
		hub:      hub,
		logger:   logger,
		interval: interval,
	}
}

func (w *OfflineDetector) Run(ctx context.Context) {
	ticker := time.NewTicker(w.interval)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			if n, err := w.Sweep(ctx); err != nil {
				w.logger.Warn("offline_detector_sweep_error", "err", err)
			} else if n > 0 {
				w.logger.Info("offline_detector_marked_offline", "count", n)
			}
		}
	}
}

func (w *OfflineDetector) Sweep(ctx context.Context) (int, error) {
	if w.db == nil {
		return 0, nil
	}
	now := time.Now().UTC()

	cursor, err := w.db.DB.Collection(database.ColDevices).Find(ctx, bson.M{"status": "online"})
	if err != nil {
		return 0, err
	}
	var online []domain.Device
	if err := cursor.All(ctx, &online); err != nil {
		return 0, err
	}
	if len(online) == 0 {
		return 0, nil
	}

	// Fetch unique project offline timeouts once per sweep.
	projIDs := make([]string, 0)
	seen := make(map[string]bool)
	for _, d := range online {
		if !seen[d.ProjectID] {
			seen[d.ProjectID] = true
			projIDs = append(projIDs, d.ProjectID)
		}
	}

	timeouts := make(map[string]time.Duration, len(projIDs))
	pc, err := w.db.DB.Collection(database.ColProjects).Find(ctx, bson.M{"_id": bson.M{"$in": projIDs}})
	if err == nil {
		var projects []domain.Project
		if err := pc.All(ctx, &projects); err == nil {
			for _, p := range projects {
				sec := p.Settings.OfflineTimeoutSec
				if sec <= 0 {
					sec = 60
				}
				timeouts[p.ID] = time.Duration(sec) * time.Second
			}
		}
	}

	staleModels := make([]mongo.WriteModel, 0)
	events := make([]any, 0)
	staleDevices := make([]domain.Device, 0)

	for _, d := range online {
		timeout, ok := timeouts[d.ProjectID]
		if !ok {
			timeout = 60 * time.Second
		}
		last := d.CreatedAt
		if d.LastSeenAt != nil && !d.LastSeenAt.IsZero() {
			last = *d.LastSeenAt
		}
		if now.Sub(last) <= timeout {
			continue
		}

		staleDevices = append(staleDevices, d)
		staleModels = append(staleModels, mongo.NewUpdateOneModel().
			SetFilter(bson.M{"_id": d.ID, "status": "online"}).
			SetUpdate(bson.M{"$set": bson.M{"status": "offline"}}))
		events = append(events, domain.EventLog{
			ID:         domain.NewULID("evt"),
			ProjectID:  d.ProjectID,
			Type:       "disconnected",
			SourceType: "device",
			SourceName: d.Name,
			Message:    fmt.Sprintf("%s timed out after %ds", d.Name, int(timeout.Seconds())),
			TS:         now,
		})
	}

	if len(staleModels) == 0 {
		return 0, nil
	}

	if _, err := w.db.DB.Collection(database.ColDevices).BulkWrite(ctx, staleModels, options.BulkWrite().SetOrdered(false)); err != nil {
		return 0, err
	}
	if _, err := w.db.DB.Collection(database.ColEventLogs).InsertMany(ctx, events, options.InsertMany().SetOrdered(false)); err != nil {
		w.logger.Warn("offline_detector_event_log_error", "err", err)
	}

	if w.onOffline != nil {
		for _, d := range staleDevices {
			w.onOffline(d.ProjectID, d.ID)
		}
	}

	if w.hub != nil {
		for _, d := range staleDevices {
			w.hub.BroadcastProject(d.ProjectID, map[string]any{
				"type":       "device_status",
				"project_id": d.ProjectID,
				"device_id":  d.ID,
				"status":     "offline",
				"protocol":   d.ActiveProtocol,
				"ts":         now.Format(time.RFC3339),
			})
		}
	}
	return len(staleDevices), nil
}
