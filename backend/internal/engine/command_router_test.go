package engine

import (
	"fmt"
	"testing"

	"github.com/justlynk/backend/internal/domain"
)

func TestCommandRouterQueueCapAndDrain(t *testing.T) {
	r := NewCommandRouter(nil, nil, nil)
	for i := 0; i < 40; i++ {
		r.EnqueueForDevice("dev_test01", domain.DeviceCommand{
			CmdID:    fmt.Sprintf("c_%d", i),
			Variable: "pump_status",
			Value:    i%2 == 0,
		})
	}

	drained := r.DrainPendingCommands("dev_test01")
	if len(drained) != maxPendingCommandsPerDevice {
		t.Fatalf("expected queue capped at %d, got %d", maxPendingCommandsPerDevice, len(drained))
	}
	if drained[0].CmdID != "c_8" || drained[len(drained)-1].CmdID != "c_39" {
		t.Fatalf("expected oldest dropped, got first=%s last=%s", drained[0].CmdID, drained[len(drained)-1].CmdID)
	}
	if again := r.DrainPendingCommands("dev_test01"); len(again) != 0 {
		t.Fatalf("expected drained queue to be empty, got %d", len(again))
	}
}
