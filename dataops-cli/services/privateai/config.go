package privateai

import (
	"fmt"
)

// Environment represents a Private AI deployment environment
type Environment struct {
	Name        string
	AccountID   string
	Region      string
	ClusterName string
	ServiceName string
	Domain      string
	AWSProfile  string
}

// Config holds the configuration for all Private AI environments
type Config struct {
	Environments map[string]*Environment
	ECR          ECRConfig
}

// ECRConfig holds ECR repository configuration
type ECRConfig struct {
	AccountID  string
	Region     string
	Repository string
}

// DefaultConfig returns the default configuration for Private AI environments
func DefaultConfig() *Config {
	return &Config{
		Environments: map[string]*Environment{
			"ctl-dev": {
				Name:        "ctl-dev",
				AccountID:   "135624721198",
				Region:      "us-east-1",
				ClusterName: "private-ai-dev",
				ServiceName: "private-ai-dev",
				Domain:      "private-ai.private.ctl-contractors.ctlinternal.org:443",
				AWSProfile:  "ctl-databricks-dev-rw",
			},
			"ctl-prod": {
				Name:        "ctl-prod",
				AccountID:   "135624721198",
				Region:      "us-east-1",
				ClusterName: "private-ai-prod",
				ServiceName: "private-ai-prod",
				Domain:      "private-ai.private.ctl-prod.ctlinternal.org",
				AWSProfile:  "ctl-databricks-prod-rw",
			},
			"ctl-external-contractors": {
				Name:        "ctl-external-contractors",
				AccountID:   "135624721198",
				Region:      "us-east-1",
				ClusterName: "private-ai-external-contractors",
				ServiceName: "private-ai-external-contractors",
				Domain:      "private-ai.private.ctl-contractors.ctlinternal.org:443",
				AWSProfile:  "ctl-databricks-dev-rw",
			},
		},
		ECR: ECRConfig{
			AccountID:  "905418297396",
			Region:     "us-east-1",
			Repository: "privacy-private-ai",
		},
	}
}

// GetEnvironment returns the environment configuration for the given name
func (c *Config) GetEnvironment(name string) (*Environment, error) {
	env, ok := c.Environments[name]
	if !ok {
		return nil, fmt.Errorf("unknown environment: %s (available: ctl-dev, ctl-prod, ctl-external-contractors)", name)
	}
	return env, nil
}

// ListEnvironments returns a list of all available environment names
func (c *Config) ListEnvironments() []string {
	envs := make([]string, 0, len(c.Environments))
	for name := range c.Environments {
		envs = append(envs, name)
	}
	return envs
}
