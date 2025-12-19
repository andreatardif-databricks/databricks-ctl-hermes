// KHP Webchat Export Lambda
//
// This Lambda function extracts 2025 webchat conversation data from MySQL,
// decrypts IP addresses using AES-256-CBC, and exports results to CSV
// in Kids Help Phone's (KHP) S3 bucket.
//
// Environment Variables:
//   - ENCRYPTION_SECRET_ARN: ARN of Secrets Manager secret containing encryption key
//   - DB_SECRET_ARN: ARN of Secrets Manager secret containing DB credentials
//   - DESTINATION_BUCKET: S3 bucket name for CSV export
//   - DESTINATION_PREFIX: S3 key prefix (default: "ctl-exports/")
//   - AWS_REGION: AWS region (default: "ca-central-1")
//   - LOG_LEVEL: Logging level (default: "INFO")
//   - SECRETS_MANAGER_ENDPOINT: Optional VPC endpoint URL for Secrets Manager (for private subnets)
package main

import (
	"context"
	"encoding/json"
	"fmt"
	"log/slog"
	"os"

	"github.com/aws/aws-lambda-go/lambda"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"

	appconfig "github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/config"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/database"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/decrypt"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/export"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/parallel"
	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/secrets"
)

// Response represents the Lambda function response.
type Response struct {
	StatusCode int    `json:"statusCode"`
	Body       string `json:"body"`
}

// ResponseBody represents the JSON body of the response.
type ResponseBody struct {
	Message      string `json:"message"`
	Version      string `json:"version"`
	Status       string `json:"status"`
	RowsExported int    `json:"rows_exported,omitempty"`
	S3Location   string `json:"s3_location,omitempty"`
	Error        string `json:"error,omitempty"`
}

var (
	version = "1.0.0"
	logger  *slog.Logger
)

func init() {
	// Configure structured logging
	logLevel := os.Getenv("LOG_LEVEL")
	var level slog.Level
	switch logLevel {
	case "DEBUG":
		level = slog.LevelDebug
	case "WARN":
		level = slog.LevelWarn
	case "ERROR":
		level = slog.LevelError
	default:
		level = slog.LevelInfo
	}

	logger = slog.New(slog.NewJSONHandler(os.Stdout, &slog.HandlerOptions{
		Level: level,
	}))
}

func handleRequest(ctx context.Context, event json.RawMessage) (Response, error) {
	logger.Info("KHP Webchat Export Lambda started", "version", version)
	logger.Debug("Received event", "event", string(event))

	// Load configuration
	cfg, err := appconfig.Load()
	if err != nil {
		return errorResponse(fmt.Errorf("configuration error: %w", err))
	}

	// Initialize AWS SDK
	awsCfg, err := config.LoadDefaultConfig(ctx, config.WithRegion(cfg.AWSRegion))
	if err != nil {
		return errorResponse(fmt.Errorf("failed to load AWS config: %w", err))
	}

	// Create secrets client using VPC endpoint (required for private subnet)
	logger.Info("Using VPC endpoint for Secrets Manager", "endpoint", cfg.SecretsManagerEndpoint)
	smClient := secretsmanager.NewFromConfig(awsCfg, func(o *secretsmanager.Options) {
		o.BaseEndpoint = &cfg.SecretsManagerEndpoint
	})
	secretsClient := secrets.NewClient(smClient)

	// Fetch secrets
	logger.Info("Fetching secrets from Secrets Manager...")

	dbCreds, err := secretsClient.GetDBCredentials(ctx, cfg.DBSecretARN)
	if err != nil {
		return errorResponse(fmt.Errorf("failed to get DB credentials: %w", err))
	}

	encryptionKey, err := secretsClient.GetEncryptionKey(ctx, cfg.EncryptionSecretARN)
	if err != nil {
		return errorResponse(fmt.Errorf("failed to get encryption key: %w", err))
	}

	// Connect to database
	logger.Info("Connecting to MySQL...", "host", dbCreds.Host, "database", dbCreds.Database)

	db, err := database.Connect(ctx, dbCreds, nil)
	if err != nil {
		return errorResponse(fmt.Errorf("database connection failed: %w", err))
	}
	defer db.Close()

	logger.Info("Database connection successful")

	// Execute webchat query
	logger.Info("Executing webchat query...")
	records, err := db.QueryWebchatConversations(ctx)
	if err != nil {
		return errorResponse(fmt.Errorf("query execution failed: %w", err))
	}
	logger.Info("Query completed", "rows", len(records))

	// Decrypt IP addresses in parallel
	logger.Info("Decrypting IP addresses...")
	parallel.ForEach(records, func(i int, r *database.WebchatRecord) {
		r.IPAddress = decrypt.Decrypt(r.IPAddress, encryptionKey)
	})
	logger.Info("Decryption completed", "total", len(records))

	// Generate CSV file
	logger.Info("Generating CSV...")
	outputFile := export.GenerateFilename("khp_webchat_export_2025")
	filePath, rowCount, err := export.ToCSV(records, outputFile)
	if err != nil {
		return errorResponse(fmt.Errorf("CSV generation failed: %w", err))
	}
	logger.Info("CSV generated", "file", filePath, "rows", rowCount)

	return successResponse(ResponseBody{
		Message:      "KHP Webchat Export completed",
		Version:      version,
		Status:       "success",
		RowsExported: rowCount,
		S3Location:   filePath, // Local file for now, will be S3 later
	})
}

func successResponse(body ResponseBody) (Response, error) {
	bodyJSON, _ := json.Marshal(body)
	logger.Info("Lambda execution completed successfully")
	return Response{
		StatusCode: 200,
		Body:       string(bodyJSON),
	}, nil
}

func errorResponse(err error) (Response, error) {
	logger.Error("Lambda execution failed", "error", err)
	body := ResponseBody{
		Message: "KHP Webchat Export failed",
		Status:  "error",
		Error:   err.Error(),
	}
	bodyJSON, _ := json.Marshal(body)
	return Response{
		StatusCode: 500,
		Body:       string(bodyJSON),
	}, nil
}

func main() {
	lambda.Start(handleRequest)
}
