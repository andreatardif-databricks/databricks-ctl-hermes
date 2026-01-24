package aws

import (
	"context"
	"fmt"

	"github.com/aws/aws-sdk-go-v2/aws"
	"github.com/aws/aws-sdk-go-v2/config"
	"github.com/aws/aws-sdk-go-v2/service/secretsmanager"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// Client represents an AWS Secrets Manager client
type Client struct {
	sm      *secretsmanager.Client
	config  aws.Config
	profile string
	region  string
}

// ClientOption is a function that configures a Client
type ClientOption func(*Client) error

// NewClient creates a new AWS Secrets Manager client with the specified profile
func NewClient(ctx context.Context, profileName string, opts ...ClientOption) (*Client, error) {
	if profileName == "" {
		return nil, util.ValidationError("AWS profile name cannot be empty", nil)
	}

	util.Debug("Initializing AWS client with profile: %s", profileName)

	// Load AWS config with the specified profile
	cfg, err := config.LoadDefaultConfig(ctx,
		config.WithSharedConfigProfile(profileName),
	)
	if err != nil {
		return nil, util.AWSError(
			fmt.Sprintf("failed to load AWS config for profile '%s'", profileName),
			err,
		).WithSuggestion("Ensure your AWS profile is configured in ~/.aws/config and credentials are valid. Try: aws sso login --profile " + profileName)
	}

	client := &Client{
		sm:      secretsmanager.NewFromConfig(cfg),
		config:  cfg,
		profile: profileName,
		region:  cfg.Region,
	}

	// Apply options
	for _, opt := range opts {
		if err := opt(client); err != nil {
			return nil, err
		}
	}

	util.Debug("AWS client initialized successfully for profile: %s (region: %s)", profileName, client.region)

	return client, nil
}

// WithRegion sets a specific region for the client
func WithRegion(region string) ClientOption {
	return func(c *Client) error {
		if region != "" {
			c.region = region
			c.config.Region = region
			c.sm = secretsmanager.NewFromConfig(c.config)
			util.Debug("AWS client region set to: %s", region)
		}
		return nil
	}
}

// GetProfile returns the AWS profile name used by this client
func (c *Client) GetProfile() string {
	return c.profile
}

// GetRegion returns the AWS region used by this client
func (c *Client) GetRegion() string {
	return c.region
}

// TestConnection tests the AWS connection by listing secrets (with max results 1)
func (c *Client) TestConnection(ctx context.Context) error {
	util.Debug("Testing AWS connection for profile: %s", c.profile)

	input := &secretsmanager.ListSecretsInput{
		MaxResults: aws.Int32(1),
	}

	_, err := c.sm.ListSecrets(ctx, input)
	if err != nil {
		return util.AWSError(
			"failed to connect to AWS Secrets Manager",
			err,
		).WithSuggestion("Verify your AWS credentials and permissions. Try: aws sts get-caller-identity --profile " + c.profile)
	}

	util.Debug("AWS connection test successful")
	return nil
}

// GetSecretsManagerClient returns the underlying Secrets Manager client
// This allows for direct SDK operations if needed
func (c *Client) GetSecretsManagerClient() *secretsmanager.Client {
	return c.sm
}
