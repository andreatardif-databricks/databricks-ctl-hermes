// Package export provides CSV export functionality.
package export

import (
	"bufio"
	"encoding/csv"
	"fmt"
	"os"
	"time"

	"github.com/CrisisTextLine/hermes/lambdas/khp-webchat-export/internal/database"
)

// ToCSV writes webchat records to a CSV file with buffered I/O for performance.
// Returns the file path and number of rows written.
func ToCSV(records []database.WebchatRecord, outputPath string) (string, int, error) {
	file, err := os.Create(outputPath)
	if err != nil {
		return "", 0, fmt.Errorf("failed to create file: %w", err)
	}
	defer file.Close()

	// Use buffered writer for better performance with large datasets
	bufferedWriter := bufio.NewWriter(file)
	writer := csv.NewWriter(bufferedWriter)

	// Write header
	if err := writer.Write([]string{"conversation_id", "start_time", "ip_address"}); err != nil {
		return "", 0, fmt.Errorf("failed to write header: %w", err)
	}

	// Write records
	for _, r := range records {
		row := []string{
			fmt.Sprintf("%d", r.ConversationID),
			r.CreatedOn.Format(time.RFC3339),
			r.IPAddress,
		}
		if err := writer.Write(row); err != nil {
			return "", 0, fmt.Errorf("failed to write row: %w", err)
		}
	}

	// Flush both CSV and buffered writer
	writer.Flush()
	if err := writer.Error(); err != nil {
		return "", 0, fmt.Errorf("csv flush error: %w", err)
	}
	if err := bufferedWriter.Flush(); err != nil {
		return "", 0, fmt.Errorf("buffer flush error: %w", err)
	}

	return outputPath, len(records), nil
}

// GenerateFilename creates a timestamped CSV filename.
func GenerateFilename(prefix string) string {
	timestamp := time.Now().UTC().Format("20060102_150405")
	return fmt.Sprintf("%s_%s.csv", prefix, timestamp)
}
