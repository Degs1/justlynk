package security

import (
	"net/http/httptest"
	"testing"
	"time"
)

func TestTokenBucketLimiterBurstAndThrottle(t *testing.T) {
	l := NewLimiter(1.0, 3, time.Minute)

	for i := 0; i < 3; i++ {
		if !l.Allow("ip:1.2.3.4") {
			t.Fatalf("expected request %d within burst to be allowed", i+1)
		}
	}
	if l.Allow("ip:1.2.3.4") {
		t.Fatal("expected 4th immediate request to be throttled")
	}
	if !l.Allow("ip:5.6.7.8") {
		t.Fatal("expected distinct client key to be allowed")
	}
}

func TestValidatorsAndCoercion(t *testing.T) {
	if !ValidVariableIdentifier("soil_moisture_1") {
		t.Fatal("expected valid identifier")
	}
	if ValidVariableIdentifier("Soil Moisture!") || ValidVariableIdentifier("1abc") {
		t.Fatal("expected invalid identifiers to be rejected")
	}

	v, err := CoerceVariableValue("float", "27.4")
	if err != nil || v.(float64) != 27.4 {
		t.Fatalf("unexpected float coercion: %v %v", v, err)
	}
	b, err := CoerceVariableValue("boolean", "ON")
	if err != nil || b.(bool) != true {
		t.Fatalf("unexpected bool coercion: %v %v", b, err)
	}
	if _, err := CoerceVariableValue("integer", "not-a-number"); err == nil {
		t.Fatal("expected invalid integer to error")
	}
	if _, err := CoerceVariableValue("float", map[string]any{"$gt": 0}); err == nil {
		t.Fatal("expected NoSQL operator map to be rejected by float coercion")
	}
}

func TestTrustedProxyAndWSOrigin(t *testing.T) {
	t.Cleanup(func() { ConfigureTrustedProxies(nil) })

	// Untrusted peer cannot spoof X-Forwarded-For.
	ConfigureTrustedProxies([]string{"10.0.0.0/8"})
	untrusted := httptest.NewRequest("GET", "/", nil)
	untrusted.RemoteAddr = "203.0.113.55:9000"
	untrusted.Header.Set("X-Forwarded-For", "198.51.100.1")
	if got := ClientIP(untrusted); got != "203.0.113.55" {
		t.Fatalf("expected untrusted XFF ignored, got %q", got)
	}

	// Trusted proxy peer honours X-Forwarded-For.
	trusted := httptest.NewRequest("GET", "/", nil)
	trusted.RemoteAddr = "10.0.0.5:9000"
	trusted.Header.Set("X-Forwarded-For", "198.51.100.77, 10.0.0.5")
	if got := ClientIP(trusted); got != "198.51.100.77" {
		t.Fatalf("expected trusted XFF parsed, got %q", got)
	}

	// Mobile client without Origin allowed; foreign browser Origin rejected.
	mobile := httptest.NewRequest("GET", "/ws/app", nil)
	mobile.Host = "api.justlynk.cloud"
	if !ValidateWSOrigin(mobile, []string{"https://app.justlynk.cloud"}) {
		t.Fatal("expected empty Origin (mobile) to be allowed")
	}
	evil := httptest.NewRequest("GET", "/ws/app", nil)
	evil.Host = "api.justlynk.cloud"
	evil.Header.Set("Origin", "https://evil.example")
	if ValidateWSOrigin(evil, []string{"https://app.justlynk.cloud"}) {
		t.Fatal("expected foreign Origin to be rejected")
	}
	allowed := httptest.NewRequest("GET", "/ws/app", nil)
	allowed.Host = "api.justlynk.cloud"
	allowed.Header.Set("Origin", "https://app.justlynk.cloud")
	if !ValidateWSOrigin(allowed, []string{"https://app.justlynk.cloud"}) {
		t.Fatal("expected allowlisted Origin to be allowed")
	}
}
