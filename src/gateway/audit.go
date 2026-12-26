package main

import (
	"context"
	"encoding/json"
	"fmt"
	"log"
	"os"
	"time"

	"cloud.google.com/go/storage"
)

func writeAudit(ctx context.Context, action, user, tokenHint string) {
	entry := map[string]any{
		"action":     action,
		"user":       user,
		"token_hint": tokenHint,
		"ts":         time.Now().UTC().Format(time.RFC3339),
	}
	body, err := json.Marshal(entry)
	if err != nil {
		log.Printf("audit marshal: %v", err)
		return
	}

	bucket := os.Getenv("GCS_AUDIT_BUCKET")
	if bucket == "" {
		log.Printf("audit %s", body)
		return
	}

	client, err := storage.NewClient(ctx)
	if err != nil {
		log.Printf("audit gcs client: %v", err)
		return
	}
	defer client.Close()

	object := fmt.Sprintf("raw/%s/%s.json", time.Now().UTC().Format("2006-01-02"), action+"-"+user)
	w := client.Bucket(bucket).Object(object).NewWriter(ctx)
	w.ContentType = "application/json"
	if _, err := w.Write(body); err != nil {
		log.Printf("audit gcs write: %v", err)
		_ = w.Close()
		return
	}
	if err := w.Close(); err != nil {
		log.Printf("audit gcs close: %v", err)
	}
}

func tokenHint(token string) string {
	if len(token) < 8 {
		return token
	}
	return token[:8]
}
