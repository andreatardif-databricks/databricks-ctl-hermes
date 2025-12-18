// Package config provides configuration loading from environment variables.
package config

import (
	"errors"
	"os"
)

// Config holds all configuration for the Lambda function.
type Config struct {
	EncryptionSecretARN string
	DBSecretARN         string
	DestinationBucket   string
	DestinationPrefix   string
	AWSRegion           string
	LogLevel            string
}

// Load reads configuration from environment variables.
// Returns an error if required variables are missing.
func Load() (*Config, error) {
	cfg := &Config{
		EncryptionSecretARN: os.Getenv("ENCRYPTION_SECRET_ARN"),
		DBSecretARN:         os.Getenv("DB_SECRET_ARN"),
		DestinationBucket:   os.Getenv("DESTINATION_BUCKET"),
		DestinationPrefix:   getEnvOrDefault("DESTINATION_PREFIX", "ctl-exports/"),
		AWSRegion:           getEnvOrDefault("AWS_REGION", "ca-central-1"),
		LogLevel:            getEnvOrDefault("LOG_LEVEL", "INFO"),
	}

	if err := cfg.Validate(); err != nil {
		return nil, err
	}

	return cfg, nil
}

// Validate checks that all required configuration values are present.
func (c *Config) Validate() error {
	if c.EncryptionSecretARN == "" {
		return errors.New("ENCRYPTION_SECRET_ARN environment variable is required")
	}
	if c.DBSecretARN == "" {
		return errors.New("DB_SECRET_ARN environment variable is required")
	}
	if c.DestinationBucket == "" {
		return errors.New("DESTINATION_BUCKET environment variable is required")
	}
	return nil
}

func getEnvOrDefault(key, defaultValue string) string {
	if value := os.Getenv(key); value != "" {
		return value
	}
	return defaultValue
}
