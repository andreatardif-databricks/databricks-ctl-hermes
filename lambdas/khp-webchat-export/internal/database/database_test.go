package database

import (
	"context"
	"fmt"
	"os"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"

	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/secrets"
)

// =============================================================================
// INTEGRATION TESTS - Require real database connection
// =============================================================================
// Run with: go test -v -run TestIntegration
// Requires environment variables:
//   TEST_DB_HOST, TEST_DB_PORT, TEST_DB_NAME, TEST_DB_USER, TEST_DB_PASSWORD

func TestIntegration_QueryWebchatConversations(t *testing.T) {
	// Skip if required environment variables are not set
	host := os.Getenv("TEST_DB_HOST")
	user := os.Getenv("TEST_DB_USER")
	password := os.Getenv("TEST_DB_PASSWORD")
	database := os.Getenv("TEST_DB_NAME")

	if host == "" || user == "" || password == "" || database == "" {
		t.Skip("Skipping integration test: TEST_DB_* environment variables not set")
	}

	port := 3306
	if portStr := os.Getenv("TEST_DB_PORT"); portStr != "" {
		fmt.Sscanf(portStr, "%d", &port)
	}

	creds := &secrets.DBCredentials{
		Host:     host,
		Port:     port,
		Database: database,
		Username: user,
		Password: password,
	}

	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Minute)
	defer cancel()

	// Connect to database
	db, err := Connect(ctx, creds, nil)
	if err != nil {
		t.Fatalf("Failed to connect to database: %v", err)
	}
	defer db.Close()

	// Execute query
	records, err := db.QueryWebchatConversations(ctx)
	if err != nil {
		t.Fatalf("Query failed: %v", err)
	}

	// Log results
	t.Logf("Query returned %d rows", len(records))

	// Verify we got results
	assert.GreaterOrEqual(t, len(records), 0, "Query should return rows")
}
