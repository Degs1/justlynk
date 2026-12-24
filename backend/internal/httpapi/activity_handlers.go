package httpapi

import (
	"net/http"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

type ActivityHandlers struct {
	db *database.MongoDB
}

func NewActivityHandlers(db *database.MongoDB) *ActivityHandlers {
	return &ActivityHandlers{db: db}
}

type activityBucket struct {
	BucketStart    string `json:"bucket_start"`
	Label          string `json:"label"`
	TelemetryCount int64  `json:"telemetry_count"`
	CommandCount   int64  `json:"command_count"`
	Count          int64  `json:"count"`
}

// HandleGet serves GET /api/v1/projects/{pid}/activity?range=24h|7d|30d.
func (h *ActivityHandlers) HandleGet(w http.ResponseWriter, r *http.Request) {
	ownerID := auth.UserIDFromContext(r.Context())
	pid := chi.URLParam(r, "pid")

	count, err := h.db.DB.Collection(database.ColProjects).CountDocuments(r.Context(), bson.M{
		"_id":      pid,
		"owner_id": ownerID,
	})
	if err != nil || count == 0 {
		WriteError(w, http.StatusNotFound, "PROJECT_NOT_FOUND", "Project not found", nil)
		return
	}

	rangeParam := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("range")))
	if rangeParam == "" {
		rangeParam = "24h"
	}

	var window time.Duration
	var labelFmt string
	switch rangeParam {
	case "24h":
		window = 24 * time.Hour
		labelFmt = "15:04"
	case "7d":
		window = 7 * 24 * time.Hour
		labelFmt = "Mon"
	case "30d":
		window = 30 * 24 * time.Hour
		labelFmt = "01/02"
	default:
		WriteError(w, http.StatusBadRequest, "INVALID_RANGE", "range must be one of: 24h, 7d, 30d", nil)
		return
	}

	const numBuckets = 12
	now := time.Now().UTC()
	start := now.Add(-window)
	bucketDur := window / numBuckets
	bucketMs := bucketDur.Milliseconds()

	telemetryCount, _ := h.db.DB.Collection(database.ColTelemetryHistory).CountDocuments(r.Context(), bson.M{
		"meta.project_id": pid,
		"ts":              bson.M{"$gte": start},
	})
	commandCount, _ := h.db.DB.Collection(database.ColEventLogs).CountDocuments(r.Context(), bson.M{
		"project_id": pid,
		"type":       "command",
		"ts":         bson.M{"$gte": start},
	})
	totalDevices, _ := h.db.DB.Collection(database.ColDevices).CountDocuments(r.Context(), bson.M{
		"project_id": pid,
		"owner_id":   ownerID,
	})
	activeDevices, _ := h.db.DB.Collection(database.ColDevices).CountDocuments(r.Context(), bson.M{
		"project_id": pid,
		"owner_id":   ownerID,
		"status":     "online",
	})

	// Protocol split aggregation (always non-null JSON object).
	protocolSplit := map[string]int64{}
	protoPipe := mongo.Pipeline{
		bson.D{{Key: "$match", Value: bson.M{
			"meta.project_id": pid,
			"ts":              bson.M{"$gte": start},
		}}},
		bson.D{{Key: "$group", Value: bson.M{
			"_id":   "$meta.protocol",
			"count": bson.M{"$sum": 1},
		}}},
	}
	if cur, err := h.db.DB.Collection(database.ColTelemetryHistory).Aggregate(r.Context(), protoPipe); err == nil {
		var rows []struct {
			ID    string `bson:"_id"`
			Count int64  `bson:"count"`
		}
		if err := cur.All(r.Context(), &rows); err == nil {
			for _, row := range rows {
				if row.ID != "" {
					protocolSplit[row.ID] = row.Count
				}
			}
		}
	}

	// Pre-populate 12 contiguous buckets.
	series := make([]activityBucket, numBuckets)
	for i := 0; i < numBuckets; i++ {
		bt := start.Add(time.Duration(i) * bucketDur)
		series[i] = activityBucket{
			BucketStart: bt.Format(time.RFC3339),
			Label:       bt.Format(labelFmt),
		}
	}

	// Bucket telemetry points using Mongo aggregation.
	telBucketPipe := mongo.Pipeline{
		bson.D{{Key: "$match", Value: bson.M{
			"meta.project_id": pid,
			"ts":              bson.M{"$gte": start, "$lte": now},
		}}},
		bson.D{{Key: "$project", Value: bson.M{
			"bucket": bson.M{
				"$floor": bson.M{
					"$divide": bson.A{
						bson.M{"$subtract": bson.A{"$ts", start}},
						bucketMs,
					},
				},
			},
		}}},
		bson.D{{Key: "$group", Value: bson.M{
			"_id":   "$bucket",
			"count": bson.M{"$sum": 1},
		}}},
	}
	if cur, err := h.db.DB.Collection(database.ColTelemetryHistory).Aggregate(r.Context(), telBucketPipe); err == nil {
		var rows []struct {
			Bucket float64 `bson:"_id"`
			Count  int64   `bson:"count"`
		}
		if err := cur.All(r.Context(), &rows); err == nil {
			for _, row := range rows {
				idx := int(row.Bucket)
				if idx < 0 {
					idx = 0
				}
				if idx >= numBuckets {
					idx = numBuckets - 1
				}
				series[idx].TelemetryCount += row.Count
				series[idx].Count += row.Count
			}
		}
	}

	// Bucket command events using Mongo aggregation.
	cmdBucketPipe := mongo.Pipeline{
		bson.D{{Key: "$match", Value: bson.M{
			"project_id": pid,
			"type":       "command",
			"ts":         bson.M{"$gte": start, "$lte": now},
		}}},
		bson.D{{Key: "$project", Value: bson.M{
			"bucket": bson.M{
				"$floor": bson.M{
					"$divide": bson.A{
						bson.M{"$subtract": bson.A{"$ts", start}},
						bucketMs,
					},
				},
			},
		}}},
		bson.D{{Key: "$group", Value: bson.M{
			"_id":   "$bucket",
			"count": bson.M{"$sum": 1},
		}}},
	}
	if cur, err := h.db.DB.Collection(database.ColEventLogs).Aggregate(r.Context(), cmdBucketPipe); err == nil {
		var rows []struct {
			Bucket float64 `bson:"_id"`
			Count  int64   `bson:"count"`
		}
		if err := cur.All(r.Context(), &rows); err == nil {
			for _, row := range rows {
				idx := int(row.Bucket)
				if idx < 0 {
					idx = 0
				}
				if idx >= numBuckets {
					idx = numBuckets - 1
				}
				series[idx].CommandCount += row.Count
				series[idx].Count += row.Count
			}
		}
	}

	// Latest 4 recent events for this project.
	var recentEvents []domain.EventLog
	evOpts := options.Find().SetSort(bson.D{{Key: "ts", Value: -1}}).SetLimit(4)
	if cur, err := h.db.DB.Collection(database.ColEventLogs).Find(r.Context(), bson.M{"project_id": pid}, evOpts); err == nil {
		_ = cur.All(r.Context(), &recentEvents)
	}
	if recentEvents == nil {
		recentEvents = []domain.EventLog{}
	}

	WriteJSON(w, http.StatusOK, map[string]any{
		"range":           rangeParam,
		"telemetry_count": telemetryCount,
		"command_count":   commandCount,
		"active_devices":  activeDevices,
		"total_devices":   totalDevices,
		"protocol_split":  protocolSplit,
		"series":          series,
		"recent_events":   recentEvents,
	})
}
