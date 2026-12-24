package engine

import (
	"context"
	"fmt"
	"log/slog"
	"math"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/justlynk/backend/internal/database"
	"github.com/justlynk/backend/internal/domain"
	"github.com/justlynk/backend/internal/realtime"
	"go.mongodb.org/mongo-driver/v2/bson"
)

const automationQueueSize = 4096

type automationEvent struct {
	kind        string // "variable" | "device_status"
	projectID   string
	variableKey string
	value       any
	deviceID    string
	status      string
	ts          time.Time
}

// AutomationEvaluator evaluates enabled project automation rules asynchronously
// off the hot telemetry/offline-detector path, enforcing per-rule cooldowns.
type AutomationEvaluator struct {
	db        *database.MongoDB
	cmdRouter *CommandRouter
	hub       *realtime.Hub
	logger    *slog.Logger

	queue  chan automationEvent
	cancel context.CancelFunc
	wg     sync.WaitGroup

	mu       sync.Mutex
	cooldown map[string]time.Time
	nowFn    func() time.Time
	stopped  bool
}

func NewAutomationEvaluator(db *database.MongoDB, cmdRouter *CommandRouter, hub *realtime.Hub, logger *slog.Logger) *AutomationEvaluator {
	if logger == nil {
		logger = slog.Default()
	}
	ctx, cancel := context.WithCancel(context.Background())
	e := &AutomationEvaluator{
		db:        db,
		cmdRouter: cmdRouter,
		hub:       hub,
		logger:    logger,
		queue:     make(chan automationEvent, automationQueueSize),
		cancel:    cancel,
		cooldown:  make(map[string]time.Time),
		nowFn:     func() time.Time { return time.Now().UTC() },
	}
	e.wg.Add(1)
	go e.loop(ctx)
	return e
}

// NotifyVariable enqueues a variable update event without blocking callers.
func (e *AutomationEvaluator) NotifyVariable(projectID, variableKey string, value any) {
	if e == nil || projectID == "" || variableKey == "" {
		return
	}
	ev := automationEvent{
		kind:        "variable",
		projectID:   projectID,
		variableKey: variableKey,
		value:       value,
		ts:          e.nowFn(),
	}
	select {
	case e.queue <- ev:
	default:
		e.logger.Warn("automation_queue_full_dropped_variable", "project_id", projectID, "variable", variableKey)
	}
}

// NotifyDeviceStatus enqueues a device online/offline transition without blocking callers.
func (e *AutomationEvaluator) NotifyDeviceStatus(projectID, deviceID, status string) {
	if e == nil || projectID == "" || deviceID == "" || status == "" {
		return
	}
	ev := automationEvent{
		kind:      "device_status",
		projectID: projectID,
		deviceID:  deviceID,
		status:    status,
		ts:        e.nowFn(),
	}
	select {
	case e.queue <- ev:
	default:
		e.logger.Warn("automation_queue_full_dropped_device_status", "project_id", projectID, "device_id", deviceID)
	}
}

// Stop cancels the background evaluator worker and waits until it exits or ctx expires.
func (e *AutomationEvaluator) Stop(ctx context.Context) {
	if e == nil {
		return
	}
	e.mu.Lock()
	if e.stopped {
		e.mu.Unlock()
		return
	}
	e.stopped = true
	e.mu.Unlock()

	e.cancel()
	done := make(chan struct{})
	go func() {
		e.wg.Wait()
		close(done)
	}()
	select {
	case <-done:
	case <-ctx.Done():
	}
}

func (e *AutomationEvaluator) loop(ctx context.Context) {
	defer e.wg.Done()
	for {
		select {
		case <-ctx.Done():
			return
		case ev := <-e.queue:
			evalCtx, cancel := context.WithTimeout(ctx, 5*time.Second)
			e.processEvent(evalCtx, ev)
			cancel()
		}
	}
}

func (e *AutomationEvaluator) processEvent(ctx context.Context, ev automationEvent) {
	if e.db == nil {
		return
	}

	var filter bson.M
	switch ev.kind {
	case "variable":
		filter = bson.M{
			"project_id":           ev.projectID,
			"enabled":              true,
			"trigger.type":         "variable_condition",
			"trigger.variable_key": ev.variableKey,
		}
	case "device_status":
		filter = bson.M{
			"project_id":     ev.projectID,
			"enabled":        true,
			"trigger.type":   "device_status",
			"trigger.status": ev.status,
		}
	default:
		return
	}

	cursor, err := e.db.DB.Collection(database.ColAutomations).Find(ctx, filter)
	if err != nil {
		e.logger.Warn("automation_query_failed", "project_id", ev.projectID, "err", err)
		return
	}
	var rules []domain.Automation
	if err := cursor.All(ctx, &rules); err != nil {
		e.logger.Warn("automation_decode_failed", "project_id", ev.projectID, "err", err)
		return
	}

	for _, rule := range rules {
		if !e.matchesRule(rule, ev) {
			continue
		}
		if !e.acquireCooldown(rule) {
			continue
		}
		e.executeRule(ctx, rule, ev)
	}
}

func (e *AutomationEvaluator) matchesRule(rule domain.Automation, ev automationEvent) bool {
	switch ev.kind {
	case "variable":
		return CompareCondition(rule.Trigger.Operator, ev.value, rule.Trigger.Threshold)
	case "device_status":
		if rule.Trigger.DeviceID != "" && rule.Trigger.DeviceID != ev.deviceID {
			return false
		}
		return rule.Trigger.Status == ev.status
	default:
		return false
	}
}

// acquireCooldown atomically checks and reserves cooldown window for a rule.
func (e *AutomationEvaluator) acquireCooldown(rule domain.Automation) bool {
	cooldownSec := rule.CooldownSec
	if cooldownSec < 0 {
		cooldownSec = 0
	}
	window := time.Duration(cooldownSec) * time.Second
	now := e.nowFn()

	e.mu.Lock()
	defer e.mu.Unlock()

	last, ok := e.cooldown[rule.ID]
	if !ok && rule.LastTriggeredAt != nil && !rule.LastTriggeredAt.IsZero() {
		last = *rule.LastTriggeredAt
		ok = true
	}
	if ok && window > 0 && now.Sub(last) < window {
		return false
	}
	e.cooldown[rule.ID] = now
	return true
}

func (e *AutomationEvaluator) executeRule(ctx context.Context, rule domain.Automation, ev automationEvent) {
	now := e.nowFn()
	summaries := make([]string, 0, len(rule.Actions))

	for _, action := range rule.Actions {
		switch action.Type {
		case "set_variable":
			if e.cmdRouter != nil && action.VariableKey != "" {
				if _, err := e.cmdRouter.DispatchCommand(ctx, rule.OwnerID, rule.ProjectID, action.VariableKey, action.Value); err != nil {
					e.logger.Warn("automation_set_variable_failed",
						"rule_id", rule.ID,
						"project_id", rule.ProjectID,
						"variable", action.VariableKey,
						"err", err,
					)
					summaries = append(summaries, fmt.Sprintf("%s=%v (failed: %v)", action.VariableKey, action.Value, err))
				} else {
					summaries = append(summaries, fmt.Sprintf("%s -> %v", action.VariableKey, action.Value))
				}
			}
		case "push_notification":
			msg := strings.TrimSpace(action.Message)
			if msg == "" {
				msg = fmt.Sprintf("Automation %s triggered", rule.Name)
			}
			e.logger.Info("automation_push_notification",
				"rule_id", rule.ID,
				"project_id", rule.ProjectID,
				"message", msg,
			)
			summaries = append(summaries, fmt.Sprintf("notify: %s", msg))
		}
	}

	if e.db != nil {
		_, _ = e.db.DB.Collection(database.ColAutomations).UpdateOne(
			ctx,
			bson.M{"_id": rule.ID},
			bson.M{
				"$inc": bson.M{"run_count": 1},
				"$set": bson.M{"last_triggered_at": now},
			},
		)
	}

	message := fmt.Sprintf("Rule triggered: %s", rule.Name)
	if len(summaries) > 0 {
		message = fmt.Sprintf("%s (%s)", rule.Name, strings.Join(summaries, ", "))
	}

	evt := domain.EventLog{
		ID:         domain.NewULID("evt"),
		ProjectID:  rule.ProjectID,
		Type:       "automation",
		SourceType: "automation",
		SourceName: rule.Name,
		Message:    message,
		Payload: map[string]any{
			"automation_id": rule.ID,
			"trigger_type":  rule.Trigger.Type,
			"event_kind":    ev.kind,
			"variable_key":  ev.variableKey,
			"value":         ev.value,
			"device_id":     ev.deviceID,
			"status":        ev.status,
		},
		TS: now,
	}

	if e.db != nil {
		_, _ = e.db.DB.Collection(database.ColEventLogs).InsertOne(ctx, evt)
	}

	if e.hub != nil {
		e.hub.BroadcastProject(rule.ProjectID, map[string]any{
			"type": "event_log",
			"event": map[string]any{
				"id":          evt.ID,
				"project_id":  rule.ProjectID,
				"type":        evt.Type,
				"source_name": evt.SourceName,
				"message":     evt.Message,
				"ts":          evt.TS.Format(time.RFC3339),
			},
		})
	}
}

// CompareCondition evaluates eq, neq, gt, gte, lt, lte across numbers, booleans, and strings.
func CompareCondition(op string, actual, threshold any) bool {
	if actual == nil || threshold == nil {
		switch op {
		case "eq":
			return actual == threshold
		case "neq":
			return actual != threshold
		default:
			return false
		}
	}

	// 1. Numeric comparison when both operands parse as finite numbers.
	if aNum, aOK := toFloat64(actual); aOK {
		if tNum, tOK := toFloat64(threshold); tOK {
			const eps = 1e-9
			switch op {
			case "eq":
				return math.Abs(aNum-tNum) <= eps
			case "neq":
				return math.Abs(aNum-tNum) > eps
			case "gt":
				return aNum > tNum
			case "gte":
				return aNum >= tNum
			case "lt":
				return aNum < tNum
			case "lte":
				return aNum <= tNum
			default:
				return false
			}
		}
	}

	// 2. Boolean comparison when both operands parse as booleans.
	if aBool, aOK := toBool(actual); aOK {
		if tBool, tOK := toBool(threshold); tOK {
			switch op {
			case "eq":
				return aBool == tBool
			case "neq":
				return aBool != tBool
			default:
				return false
			}
		}
	}

	// 3. Fallback lexicographical string comparison.
	aStr := fmt.Sprintf("%v", actual)
	tStr := fmt.Sprintf("%v", threshold)
	switch op {
	case "eq":
		return aStr == tStr
	case "neq":
		return aStr != tStr
	case "gt":
		return aStr > tStr
	case "gte":
		return aStr >= tStr
	case "lt":
		return aStr < tStr
	case "lte":
		return aStr <= tStr
	default:
		return false
	}
}

func toFloat64(v any) (float64, bool) {
	switch n := v.(type) {
	case float64:
		if math.IsNaN(n) || math.IsInf(n, 0) {
			return 0, false
		}
		return n, true
	case float32:
		f := float64(n)
		if math.IsNaN(f) || math.IsInf(f, 0) {
			return 0, false
		}
		return f, true
	case int:
		return float64(n), true
	case int32:
		return float64(n), true
	case int64:
		return float64(n), true
	case uint:
		return float64(n), true
	case uint32:
		return float64(n), true
	case uint64:
		return float64(n), true
	case string:
		f, err := strconv.ParseFloat(strings.TrimSpace(n), 64)
		if err != nil || math.IsNaN(f) || math.IsInf(f, 0) {
			return 0, false
		}
		return f, true
	default:
		return 0, false
	}
}

func toBool(v any) (bool, bool) {
	switch b := v.(type) {
	case bool:
		return b, true
	case string:
		switch strings.ToLower(strings.TrimSpace(b)) {
		case "true", "on":
			return true, true
		case "false", "off":
			return false, true
		default:
			return false, false
		}
	default:
		return false, false
	}
}
