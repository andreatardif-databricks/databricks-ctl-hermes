// Package config provides configuration loading from environment variables.
package config

import (
	"errors"
	"os"
)

// Config holds all configuration for the Lambda function.
type Config struct {
	EncryptionSecretARN    string
	DBSecretARN            string
	S3BucketName           string // S3 bucket name for CSV uploads (e.g., ctls3bucket)
	DestinationPrefix      string
	CrossAccountRoleARN    string // ARN of IAM role to assume in KHP account
	ExternalID             string // External ID for cross-account role assumption
	AWSRegion              string
	LogLevel               string
	SecretsManagerEndpoint string // VPC endpoint URL for Secrets Manager
}

// Load reads configuration from environment variables.
// Returns an error if required variables are missing.
func Load() (*Config, error) {
	cfg := &Config{
		EncryptionSecretARN:    os.Getenv("ENCRYPTION_SECRET_ARN"),
		DBSecretARN:            os.Getenv("DB_SECRET_ARN"),
		S3BucketName:           os.Getenv("S3_BUCKET_NAME"),
		DestinationPrefix:      getEnvOrDefault("DESTINATION_PREFIX", ""),
		CrossAccountRoleARN:    os.Getenv("CROSS_ACCOUNT_ROLE_ARN"),
		ExternalID:             os.Getenv("EXTERNAL_ID"),
		AWSRegion:              getEnvOrDefault("AWS_REGION", "ca-central-1"),
		LogLevel:               getEnvOrDefault("LOG_LEVEL", "INFO"),
		SecretsManagerEndpoint: os.Getenv("SECRETS_MANAGER_ENDPOINT"),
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
	if c.S3BucketName == "" {
		return errors.New("S3_BUCKET_NAME environment variable is required")
	}
	if c.CrossAccountRoleARN == "" {
		return errors.New("CROSS_ACCOUNT_ROLE_ARN environment variable is required")
	}
	if c.ExternalID == "" {
		return errors.New("EXTERNAL_ID environment variable is required")
	}
	if c.SecretsManagerEndpoint == "" {
		return errors.New("SECRETS_MANAGER_ENDPOINT environment variable is required")
	}
	return nil
}

func getEnvOrDefault(key, defaultValue string) string {
	if value := os.Getenv(key); value != "" {
		return value
	}
	return defaultValue
}
