// Package secrets provides AWS Secrets Manager integration.
package secrets

import (
	"context"
	"encoding/json"
	"fmt"
	"strconv"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"
)

// DBCredentials holds database connection parameters.
type DBCredentials struct {
	Host     string `json:"DB_HOST"`
	Port     int    `json:"-"` // Parsed from PortStr
	PortStr  string `json:"DB_PORT"`
	Database string `json:"DB_NAME"`
	Username string `json:"DB_USERNAME"`
	Password string `json:"DB_PASSWORD"`
}

// SecretsManagerAPI defines the interface for Secrets Manager operations.
// This allows for easy mocking in tests.
type SecretsManagerAPI interface {
	GetSecretValue(ctx context.Context, params *secretsmanager.GetSecretValueInput, optFns ...func(*secretsmanager.Options)) (*secretsmanager.GetSecretValueOutput, error)
}

// Client wraps the Secrets Manager API for fetching secrets.
type Client struct {
	api SecretsManagerAPI
}

// NewClient creates a new secrets client with the given API implementation.
func NewClient(api SecretsManagerAPI) *Client {
	return &Client{api: api}
}

// GetDBCredentials fetches and parses database credentials from Secrets Manager.
func (c *Client) GetDBCredentials(ctx context.Context, arn string) (*DBCredentials, error) {
	secret, err := c.getSecretString(ctx, arn)
	if err != nil {
		return nil, fmt.Errorf("failed to get DB credentials: %w", err)
	}

	var creds DBCredentials
	if err := json.Unmarshal([]byte(secret), &creds); err != nil {
		return nil, fmt.Errorf("failed to parse DB credentials JSON: %w", err)
	}

	// Parse port from string
	if creds.PortStr != "" {
		port, err := strconv.Atoi(creds.PortStr)
		if err != nil {
			return nil, fmt.Errorf("failed to parse DB_PORT as integer: %w", err)
		}
		creds.Port = port
	}

	// Set default port if not specified
	if creds.Port == 0 {
		creds.Port = 3306
	}

	if err := creds.Validate(); err != nil {
		return nil, err
	}

	return &creds, nil
}

// GetEncryptionKey fetches the plaintext encryption key from Secrets Manager.
func (c *Client) GetEncryptionKey(ctx context.Context, arn string) (string, error) {
	secret, err := c.getSecretString(ctx, arn)
	if err != nil {
		return "", fmt.Errorf("failed to get encryption key: %w", err)
	}
	return secret, nil
}

func (c *Client) getSecretString(ctx context.Context, arn string) (string, error) {
	input := &secretsmanager.GetSecretValueInput{
		SecretId: aws.String(arn),
	}

	result, err := c.api.GetSecretValue(ctx, input)
	if err != nil {
		return "", err
	}

	if result.SecretString == nil {
		return "", fmt.Errorf("secret %s has no string value", arn)
	}

	return *result.SecretString, nil
}

// Validate checks that all required credential fields are present.
func (c *DBCredentials) Validate() error {
	if c.Host == "" {
		return fmt.Errorf("DB credentials missing required field: host")
	}
	if c.Database == "" {
		return fmt.Errorf("DB credentials missing required field: database")
	}
	if c.Username == "" {
		return fmt.Errorf("DB credentials missing required field: username")
	}
	if c.Password == "" {
		return fmt.Errorf("DB credentials missing required field: password")
	}
	return nil
}
