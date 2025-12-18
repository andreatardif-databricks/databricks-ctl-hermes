package export

import (
	"context"
	"os"
	"testing"
	"time"

	"github.com/stretchr/testify/require"

	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/database"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/decrypt"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/parallel"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/secrets"
)

func TestIntegration_FullPipeline(t *testing.T) {
	host := os.Getenv("TEST_DB_HOST")
	user := os.Getenv("TEST_DB_USER")
	password := os.Getenv("TEST_DB_PASSWORD")
	dbName := os.Getenv("TEST_DB_NAME")
	encryptionKey := os.Getenv("TEST_ENCRYPTION_KEY")

	if host == "" || user == "" || password == "" || dbName == "" || encryptionKey == "" {
		t.Skip("Skipping: TEST_DB_* and TEST_ENCRYPTION_KEY not set")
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

	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Minute)
	defer cancel()

	// Connect to database
	t.Log("Connecting to database...")
	db, err := database.Connect(ctx, creds, nil)
	require.NoError(t, err)
	defer db.Close()

	// Fetch webchat records using the standard query
	t.Log("Fetching webchat records...")
	records, err := db.QueryWebchatConversations(ctx)
	require.NoError(t, err)
	require.Greater(t, len(records), 0, "No records returned")
	t.Logf("Fetched %d rows", len(records))

	// Decrypt IP addresses in parallel
	t.Log("Decrypting IP addresses...")
	start := time.Now()
	parallel.ForEach(records, func(i int, r *database.WebchatRecord) {
		r.IPAddress = decrypt.Decrypt(r.IPAddress, encryptionKey)
	})
	t.Logf("Decryption completed in %v", time.Since(start))

	// Generate CSV file
	t.Log("Generating CSV...")
	csvStart := time.Now()
	outputFile := GenerateFilename("khp_webchat_export_2025")
	filePath, rowCount, err := ToCSV(records, outputFile)
	require.NoError(t, err, "CSV generation failed")
	t.Logf("CSV generation completed in %v", time.Since(csvStart))

	t.Logf("✅ CSV saved to: %s", outputFile)
	t.Logf("✅ Total rows: %d", len(records))
}
	t.Logf("CSV generation completed in %v", time.Since(csvStart))

	t.Logf("✅ CSV saved to: %s", filePath)
	t.Logf("✅ Total rows: %d", rowCount)
}
