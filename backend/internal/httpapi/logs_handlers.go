package httpapi

import (
	"net/http"
	"regexp"
	"strconv"
	"strings"
	"time"

	"github.com/go-chi/chi/v5"
	"github.com/justlynk/backend/internal/auth"
	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"go.mongodb.org/mongo-driver/v2/bson"
	"go.mongodb.org/mongo-driver/v2/mongo/options"
)

var validEventLogTypes = map[string]bool{
	"connected":    true,
	"disconnected": true,
	"telemetry":    true,
	"command":      true,
	"automation":   true,
	"auth_failure": true,
	"error":        true,
}

type LogsHandlers struct {
	db *database.MongoDB
}

func NewLogsHandlers(db *database.MongoDB) *LogsHandlers {
	return &LogsHandlers{db: db}
}

// HandleList serves GET /api/v1/projects/{pid}/logs?type=&q=&cursor=&limit=50.
func (h *LogsHandlers) HandleList(w http.ResponseWriter, r *http.Request) {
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

	filter := bson.M{"project_id": pid}

	if evType := strings.TrimSpace(r.URL.Query().Get("type")); evType != "" {
		if !validEventLogTypes[evType] {
			WriteError(w, http.StatusBadRequest, "INVALID_LOG_TYPE", "Unsupported event log type: "+evType, nil)
			return
		}
		filter["type"] = evType
	}

	if q := strings.TrimSpace(r.URL.Query().Get("q")); q != "" {
		if len([]rune(q)) > 128 {
			WriteError(w, http.StatusBadRequest, "INVALID_QUERY", "Search query exceeds 128 characters", nil)
			return
		}
		safe := regexp.QuoteMeta(q)
		filter["$or"] = []bson.M{
			{"message": bson.M{"$regex": safe, "$options": "i"}},
			{"source_name": bson.M{"$regex": safe, "$options": "i"}},
		}
	}

	if rawCursor := strings.TrimSpace(r.URL.Query().Get("cursor")); rawCursor != "" {
		cursorTime, err := parseLogCursor(rawCursor)
		if err != nil {
			WriteError(w, http.StatusBadRequest, "INVALID_CURSOR", "cursor must be an RFC3339 timestamp", nil)
			return
		}
		filter["ts"] = bson.M{"$lt": cursorTime}
	}

	limit := 50
	if rawLimit := strings.TrimSpace(r.URL.Query().Get("limit")); rawLimit != "" {
		n, err := strconv.Atoi(rawLimit)
		if err != nil || n < 1 {
			WriteError(w, http.StatusBadRequest, "INVALID_LIMIT", "limit must be a positive integer", nil)
			return
		}
		if n > 100 {
			n = 100
		}
		limit = n
	}

	// Fetch limit+1 to determine next_cursor accurately.
	findOpts := options.Find().
		SetSort(bson.D{{Key: "ts", Value: -1}, {Key: "_id", Value: -1}}).
		SetLimit(int64(limit + 1))

	cursor, err := h.db.DB.Collection(database.ColEventLogs).Find(r.Context(), filter, findOpts)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to query event logs", nil)
		return
	}
	var logs []domain.EventLog
	if err := cursor.All(r.Context(), &logs); err != nil {
		WriteError(w, http.StatusInternalServerError, "DB_ERROR", "Failed to decode event logs", nil)
		return
	}
	if logs == nil {
		logs = []domain.EventLog{}
	}

	var nextCursor any
	if len(logs) > limit {
		logs = logs[:limit]
		nextCursor = logs[len(logs)-1].TS.UTC().Format(time.RFC3339Nano)
	}

	WriteJSON(w, http.StatusOK, map[string]any{
		"logs":        logs,
		"next_cursor": nextCursor,
	})
}

func parseLogCursor(raw string) (time.Time, error) {
	if t, err := time.Parse(time.RFC3339Nano, raw); err == nil {
		return t.UTC(), nil
	}
	t, err := time.Parse(time.RFC3339, raw)
	if err != nil {
		return time.Time{}, err
	}
	return t.UTC(), nil
}
