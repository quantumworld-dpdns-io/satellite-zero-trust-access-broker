package main

import (
	"context"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"
)

func TestHealth(t *testing.T) {
	tokenStore = newMemoryStore()
	req := httptest.NewRequest(http.MethodGet, "/health", nil)
	rr := httptest.NewRecorder()
	newMux().ServeHTTP(rr, req)
	if rr.Code != http.StatusOK || rr.Body.String() != "OK" {
		t.Fatalf("health: code=%d body=%q", rr.Code, rr.Body.String())
	}
}

func TestTelemetryRejectsMissingToken(t *testing.T) {
	tokenStore = newMemoryStore()
	req := httptest.NewRequest(http.MethodGet, "/api/telemetry", nil)
	rr := httptest.NewRecorder()
	newMux().ServeHTTP(rr, req)
	if rr.Code != http.StatusForbidden {
		t.Fatalf("expected 403, got %d", rr.Code)
	}
	body, _ := io.ReadAll(rr.Body)
	if !strings.Contains(string(body), "Forbidden") {
		t.Fatalf("body %q", body)
	}
}

func TestJITFlow(t *testing.T) {
	tokenStore = newMemoryStore()
	mux := newMux()

	tokReq := httptest.NewRequest(http.MethodGet, "/auth/token", nil)
	tokRR := httptest.NewRecorder()
	mux.ServeHTTP(tokRR, tokReq)
	if tokRR.Code != http.StatusOK {
		t.Fatalf("token: %d", tokRR.Code)
	}

	telReq := httptest.NewRequest(http.MethodGet, "/api/telemetry", nil)
	telReq.Header.Set("X-JIT-Token", stubJITToken)
	telRR := httptest.NewRecorder()
	mux.ServeHTTP(telRR, telReq)
	if telRR.Code != http.StatusOK {
		t.Fatalf("telemetry: %d body=%s", telRR.Code, telRR.Body.String())
	}
}

func TestMemoryStoreExpiry(t *testing.T) {
	store := newMemoryStore()
	if err := store.Set(context.Background(), "t", "u", time.Millisecond); err != nil {
		t.Fatal(err)
	}
	time.Sleep(5 * time.Millisecond)
	if _, err := store.Get(context.Background(), "t"); err == nil {
		t.Fatal("expected expired token")
	}
}
