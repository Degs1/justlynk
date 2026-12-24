package domain

import (
	"strings"
	"testing"
)

func TestNewULIDPrefix(t *testing.T) {
	id := NewULID("usr")
	if !strings.HasPrefix(id, "usr_") {
		t.Fatalf("expected usr_ prefix, got %q", id)
	}
	if len(id) != len("usr_")+26 {
		t.Fatalf("expected 30 chars, got %d (%q)", len(id), id)
	}
}

func TestNewSecretToken(t *testing.T) {
	raw, hash, last4, err := NewSecretToken("jk_dev")
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if !strings.HasPrefix(raw, "jk_dev_") {
		t.Fatalf("expected jk_dev_ prefix, got %q", raw)
	}
	if len(raw) != len("jk_dev_")+32 {
		t.Fatalf("expected 39 chars, got %d", len(raw))
	}
	if len(hash) != 64 {
		t.Fatalf("expected 64-char sha256 hex, got %d", len(hash))
	}
	if SHA256Hex(raw) != hash {
		t.Fatalf("hash mismatch for %q", raw)
	}
	if !strings.HasSuffix(raw, last4) || len(last4) != 4 {
		t.Fatalf("expected last4 %q to match suffix of %q", last4, raw)
	}
}
