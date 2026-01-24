package aws

import (
	"context"
	"strings"
	"testing"
)

func TestNewClient(t *testing.T) {
	tests := []struct {
		name        string
		profileName string
		wantErr     bool
		errContains string
	}{
		{
			name:        "empty profile name",
			profileName: "",
			wantErr:     true,
			errContains: "cannot be empty",
		},
		{
			name:        "non-existent profile",
			profileName: "non-existent-profile-12345",
			wantErr:     true,
			errContains: "failed to load AWS config",
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			ctx := context.Background()
			client, err := NewClient(ctx, tt.profileName)

			if tt.wantErr {
				if err == nil {
					t.Errorf("NewClient() expected error containing %q, got nil", tt.errContains)
				} else if tt.errContains != "" && !strings.Contains(err.Error(), tt.errContains) {
					t.Errorf("NewClient() error = %v, want error containing %q", err, tt.errContains)
				}
			} else {
				if err != nil {
					t.Errorf("NewClient() unexpected error = %v", err)
				}
				if client == nil {
					t.Error("NewClient() returned nil client without error")
				}
			}
		})
	}
}

func TestClientGetters(t *testing.T) {
	// This test requires a valid AWS profile to be configured
	// Skip if no valid profile is available
	t.Skip("Skipping test that requires real AWS profile")

	ctx := context.Background()
	profileName := "default"

	client, err := NewClient(ctx, profileName)
	if err != nil {
		t.Skipf("Cannot test without valid AWS profile: %v", err)
	}

	if client.GetProfile() != profileName {
		t.Errorf("GetProfile() = %v, want %v", client.GetProfile(), profileName)
	}

	region := client.GetRegion()
	if region == "" {
		t.Error("GetRegion() returned empty string")
	}

	sm := client.GetSecretsManagerClient()
	if sm == nil {
		t.Error("GetSecretsManagerClient() returned nil")
	}
}

func TestWithRegion(t *testing.T) {
	t.Skip("Skipping test that requires real AWS profile")

	ctx := context.Background()
	profileName := "default"
	testRegion := "us-west-2"

	client, err := NewClient(ctx, profileName, WithRegion(testRegion))
	if err != nil {
		t.Skipf("Cannot test without valid AWS profile: %v", err)
	}

	if client.GetRegion() != testRegion {
		t.Errorf("GetRegion() = %v, want %v", client.GetRegion(), testRegion)
	}
}

func TestTestConnection(t *testing.T) {
	t.Skip("Skipping test that requires real AWS credentials and permissions")

	ctx := context.Background()
	profileName := "default"

	client, err := NewClient(ctx, profileName)
	if err != nil {
		t.Skipf("Cannot test without valid AWS profile: %v", err)
	}

	err = client.TestConnection(ctx)
	if err != nil {
		t.Errorf("TestConnection() unexpected error = %v", err)
	}
}
