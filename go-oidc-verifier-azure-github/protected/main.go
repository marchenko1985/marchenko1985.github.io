package main

import (
	"context"
	"errors"
	"fmt"
	"log"
	"net/http"
	"strings"

	oidc "github.com/coreos/go-oidc"
)

// this is our interface - aka token is valid or not
type TokenVerifier interface {
	Verify(ctx context.Context, token string) error
}

// azure impl
type AzureVerifier struct {
	provider       *oidc.Provider
	allowedGroupID string
}

func NewAzureVerifier(ctx context.Context, tenantID string, allowedGroupID string) (*AzureVerifier, error) {
	provider, err := oidc.NewProvider(ctx, "https://login.microsoftonline.com/"+tenantID+"/v2.0")
	if err != nil {
		return nil, err
	}
	return &AzureVerifier{provider: provider, allowedGroupID: allowedGroupID}, nil
}

func (p *AzureVerifier) Verify(ctx context.Context, token string) error {
	verifier := p.provider.Verifier(&oidc.Config{SkipClientIDCheck: true})
	idToken, err := verifier.Verify(ctx, token)
	if err != nil {
		return err
	}
	var claims struct {
		Groups []string `json:"groups"`
	}
	if err := idToken.Claims(&claims); err != nil {
		return err
	}
	for _, group := range claims.Groups {
		if group == p.allowedGroupID {
			return nil
		}
	}
	return errors.New("not allowed")
}

// github impl
type GithubVerifier struct {
	provider *oidc.Provider
	owner    string
	audience string
}

func NewGithubVerifier(ctx context.Context, owner string, audience string) (*GithubVerifier, error) {
	provider, err := oidc.NewProvider(ctx, "https://token.actions.githubusercontent.com")
	if err != nil {
		return nil, err
	}
	return &GithubVerifier{provider: provider, owner: owner, audience: audience}, nil
}

func (p *GithubVerifier) Verify(ctx context.Context, token string) error {
	verifier := p.provider.Verifier(&oidc.Config{SkipClientIDCheck: true})
	idToken, err := verifier.Verify(ctx, token)
	if err != nil {
		return err
	}
	if !strings.HasPrefix(idToken.Subject, "repo:"+p.owner+"/") {
		return fmt.Errorf("not a repo:%s/* token", p.owner)
	}
	for _, audience := range idToken.Audience {
		if audience == p.audience {
			return nil
		}
	}
	return errors.New("invalid audience")
}

func getVerifiers(ctx context.Context) ([]TokenVerifier, error) {
	azure, err := NewAzureVerifier(ctx, "695e0000-0000-0000-0000-000000000c41", "00000000-0000-0000-0000-000000000001")
	if err != nil {
		return nil, err
	}
	github, err := NewGithubVerifier(ctx, "mac2000", "HelloWorld")
	if err != nil {
		return nil, err
	}
	return []TokenVerifier{azure, github}, nil
}

// our service
func main() {
	ctx := context.Background()
	verifiers, err := getVerifiers(ctx)
	if err != nil {
		log.Fatal(err)
	}

	fmt.Println("curl localhost:8080")
	log.Fatal(http.ListenAndServe(":8080", http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		// before responding with secret - check auth
		authorization := r.Header.Get("Authorization")
		if len(authorization) < 7 {
			http.Error(w, "Unauthorized", http.StatusUnauthorized)
			return
		}
		verified := false
		for _, verifier := range verifiers {
			err = verifier.Verify(ctx, authorization[7:])
			if err == nil {
				verified = true
				break
			}
		}
		if !verified {
			http.Error(w, "Forbidden", http.StatusForbidden)
			return
		}

		secret := retrieveSecret()
		fmt.Fprint(w, secret)
	})))
}

func retrieveSecret() string {
	return "I'm some secret we want to protect"
}
