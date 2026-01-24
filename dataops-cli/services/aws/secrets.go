package aws

import (
	"context"
	"crypto/subtle"
	"encoding/json"
	"fmt"

	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// SecretData represents the structure of secrets stored in AWS Secrets Manager
// Supports both workspace token format and service principal format
type SecretData struct {
	// Common fields
	WorkspaceHost  string `json:"workspace_host,omitempty"`
	Host           string `json:"host,omitempty"`
	WorkspaceToken string `json:"workspace_token,omitempty"`
	Token          string `json:"token,omitempty"`

	// Service principal specific fields
	ApplicationID      string `json:"application_id,omitempty"`
	DisplayName        string `json:"display_name,omitempty"`
	ServicePrincipalID string `json:"service_principal_id,omitempty"`
}

// GetHost returns the workspace host, checking both possible field names
func (s *SecretData) GetHost() string {
	if s.WorkspaceHost != "" {
		return s.WorkspaceHost
	}
	return s.Host
}

// GetToken returns the workspace token, checking both possible field names
func (s *SecretData) GetToken() string {
	if s.WorkspaceToken != "" {
		return s.WorkspaceToken
	}
	return s.Token
}

// GetSecret retrieves a secret from AWS Secrets Manager and parses it
func (c *Client) GetSecret(ctx context.Context, secretName string) (*SecretData, error) {
	if secretName == "" {
		return nil, util.ValidationError("secret name cannot be empty", nil)
	}

	util.Debug("Getting secret: %s (profile: %s, region: %s)", secretName, c.profile, c.region)

	input := &secretsmanager.GetSecretValueInput{
		SecretId: &secretName,
	}

	result, err := c.sm.GetSecretValue(ctx, input)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to get secret '%s'", secretName),
			err,
		).WithSuggestion(fmt.Sprintf(
			"Verify the secret exists and you have permissions. Try: aws secretsmanager get-secret-value --secret-id %s --profile %s",
			secretName, c.profile,
		))
	}

	if result.SecretString == nil {
		return nil, util.AWSError(
			fmt.Sprintf("secret '%s' has no string value", secretName),
			nil,
		).WithSuggestion("This tool only supports JSON string secrets, not binary secrets")
	}

	util.Debug("Secret retrieved, parsing JSON")

	// Parse JSON secret string
	var secretData SecretData
	if err := json.Unmarshal([]byte(*result.SecretString), &secretData); err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to parse secret '%s' as JSON", secretName),
			err,
		).WithSuggestion("Expected JSON format for workspace tokens or service principal credentials")
	}

	// Validate required fields - support both formats
	host := secretData.GetHost()
	token := secretData.GetToken()

	if host == "" {
		return nil, util.ValidationError(
			fmt.Sprintf("secret '%s' is missing workspace host field (workspace_host or host)", secretName),
			nil,
		)
	}

	if token == "" {
		return nil, util.ValidationError(
			fmt.Sprintf("secret '%s' is missing token field (workspace_token or token)", secretName),
			nil,
		)
	}

	util.Debug("Secret parsed successfully: host=%s, has_token=%v", host, token != "")

	return &secretData, nil
}

// CompareSecrets performs a secure comparison between two tokens
// Uses constant-time comparison to prevent timing attacks
func CompareSecrets(token1, token2 string) bool {
	if token1 == "" || token2 == "" {
		return false
	}

	// subtle.ConstantTimeCompare requires equal length strings
	// If lengths differ, tokens definitely don't match
	if len(token1) != len(token2) {
		return false
	}

	// Constant-time comparison to prevent timing attacks
	return subtle.ConstantTimeCompare([]byte(token1), []byte(token2)) == 1
}

// CompareTokenWithSecret retrieves a secret and compares its token with the provided token
// This is a convenience function that combines GetSecret and CompareSecrets
func (c *Client) CompareTokenWithSecret(ctx context.Context, secretName, token string) (bool, *SecretData, error) {
	secretData, err := c.GetSecret(ctx, secretName)
	if err != nil {
		return false, nil, err
	}

	match := CompareSecrets(token, secretData.GetToken())

	util.Debug("Token comparison result: %v", match)

	return match, secretData, nil
}
