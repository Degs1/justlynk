package engine

import (
	"context"
	"testing"
	"time"

	"github.com/justlynk/backend/internal/domain"
)

func TestCompareCondition(t *testing.T) {
	cases := []struct {
		name      string
		op        string
		actual    any
		threshold any
		want      bool
	}{
		// Numeric comparisons (float & int mixed)
		{"float_eq_true", "eq", 27.4, 27.4, true},
		{"float_eq_false", "eq", 27.4, 28.0, false},
		{"int_float_eq", "eq", int64(30), 30.0, true},
		{"num_neq_true", "neq", 10, 20, true},
		{"num_neq_false", "neq", 10, 10.0, false},
		{"num_gt_true", "gt", 35.1, 35, true},
		{"num_gt_false", "gt", 35, 35, false},
		{"num_gte_true", "gte", 35, 35, true},
		{"num_lt_true", "lt", 29.5, 30, true},
		{"num_lt_false", "lt", 30, 30, false},
		{"num_lte_true", "lte", 30, 30, true},
		{"num_string_coercion", "gt", "42.5", 40, true},
		// Boolean comparisons
		{"bool_eq_true", "eq", true, true, true},
		{"bool_eq_false", "eq", true, false, false},
		{"bool_neq_true", "neq", true, false, true},
		{"bool_string_eq", "eq", true, "true", true},
		{"bool_gt_false", "gt", true, false, false},
		// String comparisons
		{"str_eq_true", "eq", "ALARM", "ALARM", true},
		{"str_neq_true", "neq", "OK", "ALARM", true},
		{"str_lt_true", "lt", "alpha", "beta", true},
		{"str_gte_true", "gte", "beta", "alpha", true},
		// Nil & invalid operator
		{"nil_eq_nil", "eq", nil, nil, true},
		{"nil_gt_num", "gt", nil, 10, false},
		{"bad_op", "unknown", 10, 10, false},
	}

	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			got := CompareCondition(tc.op, tc.actual, tc.threshold)
			if got != tc.want {
				t.Fatalf("CompareCondition(%q, %v, %v) = %v, want %v", tc.op, tc.actual, tc.threshold, got, tc.want)
			}
		})
	}
}

func TestAutomationEvaluatorCooldown(t *testing.T) {
	ev := NewAutomationEvaluator(nil, nil, nil, nil)
	defer ev.Stop(context.Background())

	now := time.Date(2026, 12, 23, 12, 0, 0, 0, time.UTC)
	ev.nowFn = func() time.Time { return now }

	rule := domain.Automation{
		ID:          "aut_test_cooldown",
		ProjectID:   "prj_demo",
		OwnerID:     "usr_demo",
		Name:        "High Temp Alert",
		Enabled:     true,
		CooldownSec: 60,
	}

	if !ev.acquireCooldown(rule) {
		t.Fatal("first acquisition should succeed")
	}

	now = now.Add(30 * time.Second)
	if ev.acquireCooldown(rule) {
		t.Fatal("second acquisition inside cooldown window should be blocked")
	}

	now = now.Add(31 * time.Second)
	if !ev.acquireCooldown(rule) {
		t.Fatal("acquisition after cooldown expires should succeed")
	}

	// Honors persisted LastTriggeredAt on fresh rule cache miss
	past := now.Add(-15 * time.Second)
	persisted := domain.Automation{
		ID:              "aut_persisted_rule",
		CooldownSec:     60,
		LastTriggeredAt: &past,
	}
	if ev.acquireCooldown(persisted) {
		t.Fatal("persisted last_triggered_at within cooldown should block")
	}
}
