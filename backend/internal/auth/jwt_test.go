package auth

import (
	"testing"
)

func TestJWTSignAndVerify(t *testing.T) {
	svc := NewJWTService("super-secret-test-key-minimum-32-chars", 15, 30)

	token, err := svc.SignAccessToken("usr_01TEST", "alex@example.com")
	if err != nil {
		t.Fatalf("sign failed: %v", err)
	}

	claims, err := svc.VerifyAccessToken(token)
	if err != nil {
		t.Fatalf("verify failed: %v", err)
	}
	if claims.UserID != "usr_01TEST" || claims.Email != "alex@example.com" {
		t.Fatalf("unexpected claims: %+v", claims)
	}

	if _, err := svc.VerifyAccessToken(token + "tamper"); err == nil {
		t.Fatal("expected tampered token to be rejected")
	}

	other := NewJWTService("different-secret-key-minimum-32-chars", 15, 30)
	if _, err := other.VerifyAccessToken(token); err == nil {
		t.Fatal("expected token signed with wrong secret to be rejected")
	}
}

func TestGenerateRefreshToken(t *testing.T) {
	svc := NewJWTService("super-secret-test-key-minimum-32-chars", 15, 30)
	raw, hash, err := svc.GenerateRefreshToken()
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if raw == "" || len(hash) != 64 || raw == hash {
		t.Fatalf("invalid refresh token pair: raw=%q hash=%q", raw, hash)
	}
}
