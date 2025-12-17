package export

import (
	"context"
	"fmt"
	"os"
	"testing"
	"time"

	"github.com/stretchr/testify/require"

	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/database"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/decrypt"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/parallel"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/secrets"
)

// =============================================================================
// INTEGRATION TEST - Full pipeline: DB query -> decrypt -> CSV export
// =============================================================================
// Run with:
//   TEST_DB_HOST="..." TEST_DB_NAME="..." TEST_DB_USER="..." TEST_DB_PASSWORD="..." \
//   TEST_ENCRYPTION_KEY="..." go test -v -run TestIntegration ./internal/export/

func TestIntegration_FullPipeline(t *testing.T) {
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

	// 1. Connect to database
	t.Log("Connecting to database...")
	db, err := database.Connect(ctx, creds, nil)
	require.NoError(t, err, "Failed to connect to database")
	defer db.Close()

	// 2. Fetch all records
	t.Log("Fetching webchat records...")
	records, err := db.QueryWebchatConversations(ctx)
	require.NoError(t, err, "Query failed")
	require.Greater(t, len(records), 0, "No records returned")
	t.Logf("Fetched %d rows", len(records))

	// 3. Decrypt IP addresses in parallel
	t.Log("Decrypting IP addresses...")
	start := time.Now()
	parallel.ForEach(records, func(i int, r *database.WebchatRecord) {
		r.IPAddress = decrypt.Decrypt(r.IPAddress, encryptionKey)
	})
	t.Logf("Decryption completed in %v", time.Since(start))

	// 4. Generate CSV file
	t.Log("Generating CSV...")
	outputFile := GenerateFilename("khp_webchat_export_2025")
	filePath, rowCount, err := ToCSV(records, outputFile)
	require.NoError(t, err, "CSV generation failed")

	t.Logf("✅ CSV saved to: %s", filePath)
	t.Logf("✅ Total rows: %d", rowCount)
}
