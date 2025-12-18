package export

import (
	"bufio"
	"context"
	"database/sql"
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

// ActorRecord represents a row from the actor query
type ActorRecord struct {
	ID        int64
	IPAddress string
}

func TestIntegration_ExportActorIPs(t *testing.T) {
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

	// Connect
	t.Log("Connecting to database...")
	db, err := database.Connect(ctx, creds, nil)
	require.NoError(t, err)
	defer db.Close()

	// Query actor table
	query := `SELECT id, ip_address FROM actor`
	t.Log("Executing query...")
	rows, err := db.QueryContext(ctx, query)
	require.NoError(t, err)
	defer rows.Close()

	var records []ActorRecord
	for rows.Next() {
		var r ActorRecord
		var ip sql.NullString
		if err := rows.Scan(&r.ID, &ip); err != nil {
			t.Fatalf("Scan failed: %v", err)
		}
		if ip.Valid {
			r.IPAddress = ip.String
		}
		records = append(records, r)
	}
	t.Logf("Fetched %d rows", len(records))

	// Decrypt in parallel
	t.Log("Decrypting...")
	start := time.Now()
	parallel.ForEach(records, func(i int, r *ActorRecord) {
		r.IPAddress = decrypt.Decrypt(r.IPAddress, encryptionKey)
	})
	t.Logf("Decryption completed in %v", time.Since(start))

	// Write CSV with buffered I/O
	t.Log("Generating CSV...")
	csvStart := time.Now()
	outputFile := GenerateFilename("actor_ips_export")

	file, err := os.Create(outputFile)
	require.NoError(t, err)

	writer := bufio.NewWriter(file)
	fmt.Fprintln(writer, "id,ip_address")
	for _, r := range records {
		fmt.Fprintf(writer, "%d,%s\n", r.ID, r.IPAddress)
	}
	writer.Flush()
	file.Close()
	t.Logf("CSV generation completed in %v", time.Since(csvStart))

	t.Logf("✅ CSV saved to: %s", outputFile)
	t.Logf("✅ Total rows: %d", len(records))
}
