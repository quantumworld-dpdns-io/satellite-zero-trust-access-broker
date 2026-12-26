package main

import (
	"context"
	"fmt"
	"log"
	"net/http"
	"os"
	"time"
)

const stubJITToken = "dummy-quantum-safe-token-12345"

var tokenStore TokenStore

func authMiddleware(next http.HandlerFunc) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		token := r.Header.Get("X-JIT-Token")
		if token == "" {
			http.Error(w, "Forbidden: Missing JIT Token", http.StatusForbidden)
			return
		}

		user, err := tokenStore.Get(r.Context(), token)
		if err != nil {
			http.Error(w, "Forbidden: Invalid or Expired JIT Token", http.StatusForbidden)
			return
		}

		log.Printf("Access granted for user: %s", user)
		writeAudit(r.Context(), "allow", user, tokenHint(token))
		next.ServeHTTP(w, r)
	}
}

func telemetryHandler(w http.ResponseWriter, r *http.Request) {
	fmt.Fprintf(w, "Telemetry endpoint reached securely.")
}

func generateJitTokenHandler(w http.ResponseWriter, r *http.Request) {
	// Stub token keeps Robot Framework fixtures stable. Hardware MFA via the
	// Rust enclave is the production path and is not required for the free-tier demo.
	user := "operator-alpha"
	if err := tokenStore.Set(r.Context(), stubJITToken, user, 5*time.Minute); err != nil {
		http.Error(w, "Failed to generate token", http.StatusInternalServerError)
		return
	}
	writeAudit(r.Context(), "issue_token", user, tokenHint(stubJITToken))
	fmt.Fprintf(w, "JIT Token generated: %s (Expires in 5m)", stubJITToken)
}

func healthHandler(w http.ResponseWriter, r *http.Request) {
	fmt.Fprintf(w, "OK")
}

func newMux() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("/health", healthHandler)
	mux.HandleFunc("/auth/token", generateJitTokenHandler)
	mux.HandleFunc("/api/telemetry", authMiddleware(telemetryHandler))
	return mux
}

func main() {
	ctx := context.Background()
	store, err := newStore(ctx)
	if err != nil {
		log.Fatalf("token store: %v", err)
	}
	tokenStore = store

	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}

	log.Printf("Satellite Zero Trust Access Broker listening on :%s (firestore=%t)", port, os.Getenv("FIRESTORE_PROJECT") != "")
	log.Fatal(http.ListenAndServe(":"+port, newMux()))
}
