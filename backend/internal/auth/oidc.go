package auth

import (
	"context"
	"errors"
	"fmt"

	"google.golang.org/api/idtoken"
)

// OAuthIdentity represents verified claims extracted from an OIDC id_token.
type OAuthIdentity struct {
	Provider  string
	Subject   string
	Email     string
	Name      string
	AvatarURL string
}

// OIDCVerifier verifies third-party OAuth identity tokens (Google OAuth for MVP).
type OIDCVerifier interface {
	Verify(ctx context.Context, provider, idToken string) (*OAuthIdentity, error)
}

type GoogleOIDCVerifier struct {
	clientID string
}

func NewGoogleOIDCVerifier(clientID string) *GoogleOIDCVerifier {
	return &GoogleOIDCVerifier{clientID: clientID}
}

func (v *GoogleOIDCVerifier) Verify(ctx context.Context, provider, idToken string) (*OAuthIdentity, error) {
	if provider != "google" {
		return nil, fmt.Errorf("unsupported oauth provider: %s", provider)
	}
	if idToken == "" {
		return nil, errors.New("missing id_token")
	}
	if v.clientID == "" {
		return nil, errors.New("GOOGLE_OAUTH_CLIENT_ID is not configured")
	}
	payload, err := idtoken.Validate(ctx, idToken, v.clientID)
	if err != nil {
		return nil, fmt.Errorf("invalid google id_token: %w", err)
	}
	email, _ := payload.Claims["email"].(string)
	name, _ := payload.Claims["name"].(string)
	avatar, _ := payload.Claims["picture"].(string)
	if payload.Subject == "" || email == "" {
		return nil, errors.New("google id_token missing required subject or email claim")
	}
	if name == "" {
		name = email
	}
	return &OAuthIdentity{
		Provider:  "google",
		Subject:   payload.Subject,
		Email:     email,
		Name:      name,
		AvatarURL: avatar,
	}, nil
}
