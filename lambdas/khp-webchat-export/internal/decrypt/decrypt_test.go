package decrypt

import (
	"context"
	"fmt"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/stretchr/testify/assert"
	"github.com/stretchr/testify/require"

	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/database"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/parallel"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/secrets"
)

// =============================================================================
// INTEGRATION TEST - Fetches rows from DB and decrypts IP addresses
// =============================================================================
// Run with:
//   TEST_DB_HOST="..." TEST_DB_NAME="..." TEST_DB_USER="..." TEST_DB_PASSWORD="..." \
//   TEST_ENCRYPTION_KEY="..." go test -v -run TestIntegration ./internal/decrypt/

func TestIntegration_DecryptWebchatIPAddresses(t *testing.T) {
	// Skip if required environment variables are not set
	host := os.Getenv("TEST_DB_HOST")
	user := os.Getenv("TEST_DB_USER")
	password := os.Getenv("TEST_DB_PASSWORD")
	dbName := os.Getenv("TEST_DB_NAME")
	encryptionKey := os.Getenv("TEST_ENCRYPTION_KEY")

	if host == "" || user == "" || password == "" || dbName == "" || encryptionKey == "" {
		t.Skip("Skipping integration test: TEST_DB_* and TEST_ENCRYPTION_KEY environment variables not set")
	}

	port := 3306
	if portStr := os.Getenv("TEST_DB_PORT"); portStr != "" {
		fmt.Sscanf(portStr, "%d", &port)
	}

	creds := &secrets.DBCredentials{
		Host:     host,
		Port:     port,
		Database: dbName,
		Username: user,
		Password: password,
	}

	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Minute)
	defer cancel()

	// Connect to database
	db, err := database.Connect(ctx, creds, nil)
	require.NoError(t, err, "Failed to connect to database")
	defer db.Close()

	// Fetch all records
	records, err := db.QueryWebchatConversations(ctx)
	require.NoError(t, err, "Query failed")
	require.Greater(t, len(records), 0, "No records returned")

	t.Logf("Fetched %d rows, starting parallel decryption...", len(records))

	start := time.Now()

	// Parallel decryption of ALL rows
	parallel.ForEach(records, func(i int, r *database.WebchatRecord) {
		r.IPAddress = Decrypt(r.IPAddress, encryptionKey)
	})

	elapsed := time.Since(start)
	t.Logf("Decryption completed in %v", elapsed)

	// Count successes and failures
	successCount := 0
	failCount := 0
	for _, r := range records {
		if strings.HasPrefix(r.IPAddress, "Error:") {
			failCount++
		} else {
			successCount++
		}
	}
	t.Logf("Results: %d processed, %d successful, %d failed", len(records), successCount, failCount)
	assert.Equal(t, len(records), successCount, "All decryptions should succeed")
}
