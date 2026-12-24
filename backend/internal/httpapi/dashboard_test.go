package httpapi

import (
	"testing"
	"time"

	"github.com/justlynk/backend/internal/domain"
	"github.com/justlynk/backend/internal/security"
)

func TestValidWidgetTypes(t *testing.T) {
	locked := []string{
		"value", "gauge", "chart", "switch", "slider", "button",
		"led", "label", "temperature", "joystick", "image", "map",
	}
	for _, w := range locked {
		if !security.ValidWidgetType(w) {
			t.Fatalf("expected locked widget type %q to be valid", w)
		}
	}
	if security.ValidWidgetType("unknown_widget") {
		t.Fatal("expected unknown widget type to be rejected")
	}
}

func TestDownsampleHistoryBounds(t *testing.T) {
	base := time.Date(2026, 12, 23, 8, 0, 0, 0, time.UTC)
	raw := make([]domain.TelemetryPoint, 1000)
	for i := range raw {
		raw[i] = domain.TelemetryPoint{
			TS:    base.Add(time.Duration(i) * time.Second),
			Value: float64(i),
		}
	}

	out := downsampleHistory(raw, 300)
	if len(out) != 300 {
		t.Fatalf("expected 300 downsampled points, got %d", len(out))
	}
	if out[0].Value.(float64) != 0 || out[len(out)-1].Value.(float64) != 999 {
		t.Fatalf("expected endpoints preserved, got first=%v last=%v", out[0].Value, out[len(out)-1].Value)
	}
}
