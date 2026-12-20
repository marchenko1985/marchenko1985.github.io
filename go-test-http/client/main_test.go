package main

import (
	"encoding/json"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
)

func TestWithServer(t *testing.T) {
	want := "cats have nine lives"

	s := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		// here we may write as much conditions as we want
		// e.g.:
		// if r.Method != http.MethodGet { ... }
		// if r.URL.Path != "/fact" { ... }
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(map[string]string{
			"fact": want,
		})
	}))
	defer s.Close()

	// `s.URL` is the URL of the test server
	// if, we would pass `http.Client` as a parameter to the repository
	// we would pass `s.Client()` instead of `http.Client`
	r := NewRepository(s.URL)
	got, err := r.GetRandomFactAboutCats()
	if err != nil {
		t.Fatal(err)
	}
	if got != want {
		t.Errorf("got %q, want %q", got, want)
	}
}

func TestWithFake(t *testing.T) {
	client := &http.Client{
		Transport: FakeService(func(req *http.Request) (*http.Response, error) {
			// the same way, here we may introduce as much conditions as we want
			return &http.Response{
				StatusCode: http.StatusOK,
				Header: http.Header{
					"Content-Type": []string{"application/json"},
				},
				Body: io.NopCloser(strings.NewReader(`{"fact":"cats have nine lives"}`)),
			}, nil
		}),
	}

	// once again, at the very end the goal is to pass `http.Client`
	r := &repository{
		address: "https://example.org/fact",
		client:  client,
	}

	got, err := r.GetRandomFactAboutCats()
	if err != nil {
		t.Fatal(err)
	}

	want := "cats have nine lives"
	if got != want {
		t.Errorf("got %q, want %q", got, want)
	}
}

// our fake service definition
type FakeService func(*http.Request) (*http.Response, error)

// with single method, that will be called instead of http.Client
func (fake FakeService) RoundTrip(req *http.Request) (*http.Response, error) {
	return fake(req)
}
