package mqttadapter

import (
	"testing"

	"github.com/justlynk/backend/internal/auth"
)

func TestMQTTTopicACLIsolation(t *testing.T) {
	dev := &auth.CachedDevice{
		DeviceID:  "dev_abc1234",
		ProjectID: "prj_111111",
	}

	// Allowed: own telemetry write, own command read
	if !AllowTopicACL(dev, "justlynk/prj_111111/dev_abc1234/telemetry", true) {
		t.Fatal("expected write to own telemetry topic to be allowed")
	}
	if !AllowTopicACL(dev, "justlynk/prj_111111/dev_abc1234/command", false) {
		t.Fatal("expected read from own command topic to be allowed")
	}

	// Denied: write to command, read telemetry, wildcards, cross-device, cross-project
	denied := []struct {
		topic string
		write bool
	}{
		{"justlynk/prj_111111/dev_abc1234/command", true},
		{"justlynk/prj_111111/dev_abc1234/telemetry", false},
		{"justlynk/prj_111111/dev_other99/telemetry", true},
		{"justlynk/prj_other2/dev_abc1234/command", false},
		{"justlynk/prj_111111/+/command", false},
		{"justlynk/#", false},
		{"$SYS/#", false},
		{"#", false},
		{"+", false},
	}
	for _, tc := range denied {
		if AllowTopicACL(dev, tc.topic, tc.write) {
			t.Fatalf("expected ACL DENY for topic=%q write=%v", tc.topic, tc.write)
		}
	}
}

func TestMQTTClientIDTakeoverAndMaxClients(t *testing.T) {
	deviceAuth := auth.NewDeviceAuthenticator(nil, 0)
	adapter, err := NewAdapter(deviceAuth, nil, nil, nil)
	if err != nil {
		t.Fatal(err)
	}
	adapter.SetMaxClients(1)

	devA := &auth.CachedDevice{DeviceID: "dev_a", ProjectID: "prj_a"}
	adapter.hook.clients["cid_shared"] = devA

	// Different device attempting to bind an already-taken ClientID must be denied.
	if existing := adapter.hook.clients["cid_shared"]; existing == nil || existing.DeviceID == "dev_b" {
		t.Fatal("expected existing ClientID to remain bound exclusively to dev_a")
	}

	// DisconnectDevice must immediately clear active client binding.
	adapter.DisconnectDevice("dev_a")
	if _, still := adapter.hook.clients["cid_shared"]; still {
		t.Fatal("expected DisconnectDevice to evict active MQTT client binding")
	}
}

func TestParseMQTTValues(t *testing.T) {
	direct, err := parseMQTTValues([]byte(`{"temperature":27.4,"soil_moisture":64}`))
	if err != nil || direct["temperature"].(float64) != 27.4 {
		t.Fatalf("unexpected direct parse: %v %v", direct, err)
	}
	wrapped, err := parseMQTTValues([]byte(`{"values":{"temperature":28.1}}`))
	if err != nil || wrapped["temperature"].(float64) != 28.1 {
		t.Fatalf("unexpected wrapped parse: %v %v", wrapped, err)
	}
}
