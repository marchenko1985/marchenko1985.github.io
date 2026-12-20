package main

import (
	"io"
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestWithServer(t *testing.T) {
	// note: we are bootstraping whole server here
	s := httptest.NewServer(http.HandlerFunc(hello))
	defer s.Close()

	req, err := http.NewRequest(http.MethodGet, s.URL, nil)
	if err != nil {
		t.Fatal(err)
	}

	// note - we are using `http.DefaultClient` here, so actual requests will be sent
	res, err := http.DefaultClient.Do(req)
	if err != nil {
		t.Fatal(err)
	}
	defer res.Body.Close()
	body, err := io.ReadAll(res.Body)
	if err != nil {
		t.Fatal(err)
	}
	got := string(body)
	want := "Hello World\n"
	if got != want {
		t.Errorf("got %q, want %q", got, want)
	}
}

func TestWithRecorder(t *testing.T) {
	req := httptest.NewRequest(http.MethodGet, "/", nil)
	recorder := httptest.NewRecorder()

	// instead of real request, we are calling our handler directly
	// passing `recorder` as a response writer
	hello(recorder, req)

	// after handler is called we can extract response from recorder
	res := recorder.Result()

	// rest is the same as in the previous test
	defer res.Body.Close()
	body, err := io.ReadAll(res.Body)
	if err != nil {
		t.Fatal(err)
	}
	got := string(body)
	want := "Hello World\n"
	if got != want {
		t.Errorf("got %q, want %q", got, want)
	}
}
