package main

import (
	"context"
	"errors"
	"os"
	"sync"
	"time"

	"cloud.google.com/go/firestore"
)

var errTokenNotFound = errors.New("token not found")

// TokenStore persists JIT tokens. Memory is the zero-cost local/CI default;
// Firestore is used when FIRESTORE_PROJECT is set.
type TokenStore interface {
	Set(ctx context.Context, token, user string, ttl time.Duration) error
	Get(ctx context.Context, token string) (string, error)
}

type memoryItem struct {
	user      string
	expiresAt time.Time
}

type memoryStore struct {
	mu    sync.Mutex
	items map[string]memoryItem
}

func newMemoryStore() *memoryStore {
	return &memoryStore{items: make(map[string]memoryItem)}
}

func (s *memoryStore) Set(_ context.Context, token, user string, ttl time.Duration) error {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.items[token] = memoryItem{user: user, expiresAt: time.Now().Add(ttl)}
	return nil
}

func (s *memoryStore) Get(_ context.Context, token string) (string, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	item, ok := s.items[token]
	if !ok || time.Now().After(item.expiresAt) {
		delete(s.items, token)
		return "", errTokenNotFound
	}
	return item.user, nil
}

type firestoreStore struct {
	client *firestore.Client
}

func newFirestoreStore(ctx context.Context, projectID string) (*firestoreStore, error) {
	client, err := firestore.NewClient(ctx, projectID)
	if err != nil {
		return nil, err
	}
	return &firestoreStore{client: client}, nil
}

func (s *firestoreStore) Set(ctx context.Context, token, user string, ttl time.Duration) error {
	_, err := s.client.Collection("jit_tokens").Doc(token).Set(ctx, map[string]any{
		"user":       user,
		"expires_at": time.Now().Add(ttl),
	})
	return err
}

func (s *firestoreStore) Get(ctx context.Context, token string) (string, error) {
	snap, err := s.client.Collection("jit_tokens").Doc(token).Get(ctx)
	if err != nil {
		return "", errTokenNotFound
	}
	var doc struct {
		User      string    `firestore:"user"`
		ExpiresAt time.Time `firestore:"expires_at"`
	}
	if err := snap.DataTo(&doc); err != nil {
		return "", err
	}
	if time.Now().After(doc.ExpiresAt) {
		return "", errTokenNotFound
	}
	return doc.User, nil
}

func newStore(ctx context.Context) (TokenStore, error) {
	project := os.Getenv("FIRESTORE_PROJECT")
	if project == "" {
		return newMemoryStore(), nil
	}
	return newFirestoreStore(ctx, project)
}
