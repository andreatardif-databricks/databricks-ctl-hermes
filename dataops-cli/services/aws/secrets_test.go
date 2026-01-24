package aws

import (
	"context"
	"encoding/json"
	"testing"
)

func TestCompareSecrets(t *testing.T) {
	tests := []struct {
		name   string
		token1 string
		token2 string
		want   bool
	}{
		{
			name:   "matching tokens",
			token1: "dapi1234567890abcdef",
			token2: "dapi1234567890abcdef",
			want:   true,
		},
		{
			name:   "different tokens",
			token1: "dapi1111111111111111",
			token2: "dapi2222222222222222",
			want:   false,
		},
		{
			name:   "different lengths",
			token1: "dapi123",
			token2: "dapi1234567890abcdef",
			want:   false,
		},
		{
			name:   "empty token1",
			token1: "",
			token2: "dapi1234567890abcdef",
			want:   false,
		},
		{
			name:   "empty token2",
			token1: "dapi1234567890abcdef",
			token2: "",
			want:   false,
		},
		{
			name:   "both empty",
			token1: "",
			token2: "",
			want:   false,
		},
		{
			name:   "case sensitive",
			token1: "dapiABCDEF",
			token2: "dapiabcdef",
			want:   false,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := CompareSecrets(tt.token1, tt.token2)
			if got != tt.want {
				t.Errorf("CompareSecrets() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestGetSecret_EmptyName(t *testing.T) {
	t.Skip("Skipping test that requires real AWS client")

	ctx := context.Background()
	client, err := NewClient(ctx, "test-profile")
	if err != nil {
		t.Skip("Cannot create client without valid AWS profile")
	}

	_, err = client.GetSecret(ctx, "")
	if err == nil {
		t.Error("GetSecret() with empty name should return error")
	}
}

func TestGetSecret_Integration(t *testing.T) {
	// This test requires:
	// 1. Valid AWS profile configured
	// 2. Existing secret in Secrets Manager
	// 3. Secret with proper JSON format
	t.Skip("Skipping integration test that requires real AWS resources")

	ctx := context.Background()
	profileName := "default"
	secretName := "test/databricks/token"

	client, err := NewClient(ctx, profileName)
	if err != nil {
		t.Skipf("Cannot test without valid AWS profile: %v", err)
	}

	secretData, err := client.GetSecret(ctx, secretName)
	if err != nil {
		t.Errorf("GetSecret() error = %v", err)
		return
	}

	if secretData.WorkspaceHost == "" {
		t.Error("GetSecret() returned empty workspace_host")
	}

	if secretData.WorkspaceToken == "" {
		t.Error("GetSecret() returned empty workspace_token")
	}
}

func TestCompareTokenWithSecret_Integration(t *testing.T) {
	t.Skip("Skipping integration test that requires real AWS resources")

	ctx := context.Background()
	profileName := "default"
	secretName := "test/databricks/token"
	testToken := "dapi1234567890abcdef"

	client, err := NewClient(ctx, profileName)
	if err != nil {
		t.Skipf("Cannot test without valid AWS profile: %v", err)
	}

	match, secretData, err := client.CompareTokenWithSecret(ctx, secretName, testToken)
	if err != nil {
		t.Errorf("CompareTokenWithSecret() error = %v", err)
		return
	}

	if secretData == nil {
		t.Error("CompareTokenWithSecret() returned nil secretData")
	}

	// We expect false since we're using a test token
	if match {
		t.Log("Token matched (unexpected but not necessarily wrong)")
	}
}

func TestSecretData_JSONParsing(t *testing.T) {
	tests := []struct {
		name      string
		json      string
		wantErr   bool
		wantHost  string
		wantToken string
	}{
		{
			name:      "valid JSON",
			json:      `{"workspace_host":"https://example.databricks.com","workspace_token":"dapi123"}`,
			wantErr:   false,
			wantHost:  "https://example.databricks.com",
			wantToken: "dapi123",
		},
		{
			name:    "invalid JSON",
			json:    `{invalid json}`,
			wantErr: true,
		},
		{
			name:      "missing fields",
			json:      `{"other_field":"value"}`,
			wantErr:   false,
			wantHost:  "",
			wantToken: "",
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			var secretData SecretData
			err := json.Unmarshal([]byte(tt.json), &secretData)

			if tt.wantErr {
				if err == nil {
					t.Error("Expected error for invalid JSON")
				}
				return
			}

			if err != nil {
				t.Errorf("Unexpected error: %v", err)
				return
			}

			if secretData.WorkspaceHost != tt.wantHost {
				t.Errorf("WorkspaceHost = %v, want %v", secretData.WorkspaceHost, tt.wantHost)
			}

			if secretData.WorkspaceToken != tt.wantToken {
				t.Errorf("WorkspaceToken = %v, want %v", secretData.WorkspaceToken, tt.wantToken)
			}
		})
	}
}
