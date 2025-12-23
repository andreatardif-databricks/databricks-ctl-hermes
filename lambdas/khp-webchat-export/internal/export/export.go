// Package export provides CSV generation and S3 upload functionality.
package export

import (
	"bytes"
	"context"
	"encoding/csv"
	"fmt"
	"time"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/s3"

	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/database"
)

// ToBytes generates CSV data in memory for S3 upload.
// Returns the CSV bytes and number of rows written.
func ToBytes(records []database.WebchatRecord) ([]byte, int, error) {
	var buf bytes.Buffer
	writer := csv.NewWriter(&buf)

	// Write header
	if err := writer.Write([]string{"conversation_id", "start_time", "ip_address"}); err != nil {
		return nil, 0, fmt.Errorf("failed to write header: %w", err)
	}

	// Write records
	for _, r := range records {
		row := []string{
			fmt.Sprintf("%d", r.ConversationID),
			r.CreatedOn.Format(time.RFC3339),
			r.IPAddress,
		}
		if err := writer.Write(row); err != nil {
			return nil, 0, fmt.Errorf("failed to write row: %w", err)
		}
	}

	writer.Flush()
	if err := writer.Error(); err != nil {
		return nil, 0, fmt.Errorf("csv flush error: %w", err)
	}

	return buf.Bytes(), len(records), nil
}

// UploadToS3 uploads CSV data to S3 via access point.
// Returns the full S3 path (access point ARN + key).
func UploadToS3(ctx context.Context, s3Client *s3.Client, accessPointARN, prefix, filename string, data []byte) (string, error) {
	key := prefix + filename

	_, err := s3Client.PutObject(ctx, &s3.PutObjectInput{
		Bucket:      aws.String(accessPointARN),
		Key:         aws.String(key),
		Body:        bytes.NewReader(data),
		ContentType: aws.String("text/csv"),
	})
	if err != nil {
		return "", fmt.Errorf("failed to upload to S3: %w", err)
	}

	return fmt.Sprintf("%s/%s", accessPointARN, key), nil
}

// GenerateFilename creates a timestamped CSV filename.
func GenerateFilename(prefix string) string {
	timestamp := time.Now().UTC().Format("20060102_150405")
	return fmt.Sprintf("%s_%s.csv", prefix, timestamp)
}
