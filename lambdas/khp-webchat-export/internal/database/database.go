// Package database provides MySQL database connection management.
package database

import (
	"context"
	"database/sql"
	"fmt"
	"time"

	_ "github.com/go-sql-driver/mysql"

	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/secrets"
)

// DB wraps a SQL database connection with additional functionality.
type DB struct {
	*sql.DB
}

// Config holds database connection configuration.
type Config struct {
	MaxOpenConns    int
	MaxIdleConns    int
	ConnMaxLifetime time.Duration
	ConnMaxIdleTime time.Duration
	ConnectTimeout  time.Duration
	ReadTimeout     time.Duration
}

// DefaultConfig returns sensible defaults for Lambda execution.
func DefaultConfig() *Config {
	return &Config{
		MaxOpenConns:    10,
		MaxIdleConns:    5,
		ConnMaxLifetime: 5 * time.Minute,
		ConnMaxIdleTime: 1 * time.Minute,
		ConnectTimeout:  10 * time.Second,
		ReadTimeout:     30 * time.Second,
	}
}

// Connect establishes a connection to the MySQL database using the provided credentials.
func Connect(ctx context.Context, creds *secrets.DBCredentials, cfg *Config) (*DB, error) {
	if cfg == nil {
		cfg = DefaultConfig()
	}

	dsn := buildDSN(creds, cfg)

	db, err := sql.Open("mysql", dsn)
	if err != nil {
		return nil, fmt.Errorf("failed to open database connection: %w", err)
	}

	// Configure connection pool
	db.SetMaxOpenConns(cfg.MaxOpenConns)
	db.SetMaxIdleConns(cfg.MaxIdleConns)
	db.SetConnMaxLifetime(cfg.ConnMaxLifetime)
	db.SetConnMaxIdleTime(cfg.ConnMaxIdleTime)

	// Verify connectivity
	pingCtx, cancel := context.WithTimeout(ctx, cfg.ConnectTimeout)
	defer cancel()

	if err := db.PingContext(pingCtx); err != nil {
		db.Close()
		return nil, fmt.Errorf("failed to ping database: %w", err)
	}

	return &DB{DB: db}, nil
}

// buildDSN constructs a MySQL DSN from credentials and configuration.
func buildDSN(creds *secrets.DBCredentials, cfg *Config) string {
	// Format: user:password@tcp(host:port)/database?params
	return fmt.Sprintf(
		"%s:%s@tcp(%s:%d)/%s?parseTime=true&timeout=%s&readTimeout=%s&writeTimeout=%s&loc=UTC",
		creds.Username,
		creds.Password,
		creds.Host,
		creds.Port,
		creds.Database,
		cfg.ConnectTimeout,
		cfg.ReadTimeout,
		cfg.ReadTimeout, // Use same timeout for write
	)
}

// BuildDSNForTest is exported for testing purposes only.
// It allows testing DSN construction without establishing a real connection.
func BuildDSNForTest(creds *secrets.DBCredentials, cfg *Config) string {
	if cfg == nil {
		cfg = DefaultConfig()
	}
	return buildDSN(creds, cfg)
}

// WebchatRecord represents a single webchat conversation record from the database.
type WebchatRecord struct {
	ConversationID int64
	CreatedOn      time.Time
	IPAddress      string // Encrypted, needs decryption
}

// webchatQuery is the SQL query for extracting 2025 webchat conversations.
const webchatQuery = `
	SELECT DISTINCT cp.conversation_id,
		cp.created_on,
		a.ip_address
	FROM actor a
	JOIN conversation_participation cp
		ON cp.actor_id = a.id
		AND a.type = 'Webchat'
		AND cp.interaction = 'texter'
		AND cp.created_on BETWEEN '2025-01-01 00:00:00' AND '2026-01-01 00:00:00'
`

// QueryWebchatConversations fetches all 2025 webchat conversations from the database.
// Returns a slice of WebchatRecord containing conversation_id, created_on, and encrypted ip_address.
func (db *DB) QueryWebchatConversations(ctx context.Context) ([]WebchatRecord, error) {
	rows, err := db.QueryContext(ctx, webchatQuery)
	if err != nil {
		return nil, fmt.Errorf("failed to execute webchat query: %w", err)
	}
	defer rows.Close()

	var records []WebchatRecord
	for rows.Next() {
		var r WebchatRecord
		var ipAddress sql.NullString

		if err := rows.Scan(&r.ConversationID, &r.CreatedOn, &ipAddress); err != nil {
			return nil, fmt.Errorf("failed to scan row: %w", err)
		}

		if ipAddress.Valid {
			r.IPAddress = ipAddress.String
		}

		records = append(records, r)
	}

	if err := rows.Err(); err != nil {
		return nil, fmt.Errorf("error iterating rows: %w", err)
	}

	return records, nil
}
