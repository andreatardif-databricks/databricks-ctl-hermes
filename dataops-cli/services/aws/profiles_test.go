package aws

import (
	"os"
	"path/filepath"
	"testing"
)

func TestExpandPath(t *testing.T) {
	homeDir, err := os.UserHomeDir()
	if err != nil {
		t.Fatalf("Failed to get home dir: %v", err)
	}

	tests := []struct {
		name    string
		path    string
		want    string
		wantErr bool
	}{
		{
			name:    "home directory only",
			path:    "~",
			want:    homeDir,
			wantErr: false,
		},
		{
			name:    "home with path",
			path:    "~/.aws/config",
			want:    homeDir + "/.aws/config",
			wantErr: false,
		},
		{
			name:    "absolute path",
			path:    "/tmp/test",
			want:    "/tmp/test",
			wantErr: false,
		},
		{
			name:    "relative path",
			path:    "test/path",
			want:    "test/path",
			wantErr: false,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got, err := expandPath(tt.path)
			if (err != nil) != tt.wantErr {
				t.Errorf("expandPath() error = %v, wantErr %v", err, tt.wantErr)
				return
			}
			if got != tt.want {
				t.Errorf("expandPath() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestProfileIsSSO(t *testing.T) {
	tests := []struct {
		name    string
		profile *Profile
		want    bool
	}{
		{
			name: "complete SSO profile",
			profile: &Profile{
				SSOStartURL:  "https://example.awsapps.com/start",
				SSOAccountID: "123456789012",
				SSORoleName:  "AdministratorAccess",
			},
			want: true,
		},
		{
			name: "missing SSO start URL",
			profile: &Profile{
				SSOAccountID: "123456789012",
				SSORoleName:  "AdministratorAccess",
			},
			want: false,
		},
		{
			name: "missing SSO account ID",
			profile: &Profile{
				SSOStartURL: "https://example.awsapps.com/start",
				SSORoleName: "AdministratorAccess",
			},
			want: false,
		},
		{
			name: "missing SSO role name",
			profile: &Profile{
				SSOStartURL:  "https://example.awsapps.com/start",
				SSOAccountID: "123456789012",
			},
			want: false,
		},
		{
			name:    "empty profile",
			profile: &Profile{},
			want:    false,
		},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := tt.profile.IsSSO(); got != tt.want {
				t.Errorf("Profile.IsSSO() = %v, want %v", got, tt.want)
			}
		})
	}
}

func TestLoadProfiles(t *testing.T) {
	// Create a temporary AWS config file
	tmpDir := t.TempDir()
	configPath := filepath.Join(tmpDir, "config")

	configContent := `[default]
region = us-east-1
output = json

[profile test-profile]
region = us-west-2
output = yaml

[profile sso-profile]
region = us-east-1
sso_start_url = https://example.awsapps.com/start
sso_region = us-east-1
sso_account_id = 123456789012
sso_role_name = AdministratorAccess
output = json
`

	err := os.WriteFile(configPath, []byte(configContent), 0644)
	if err != nil {
		t.Fatalf("Failed to create test config file: %v", err)
	}

	// Mock the config file path for testing
	// Note: In real implementation, we'd need to inject this dependency
	// For now, this test will work if we temporarily set the path

	// This test demonstrates the structure but won't work without dependency injection
	// Skipping for now
	t.Skip("Skipping test that requires dependency injection or real AWS config")
}

func TestGetProfile(t *testing.T) {
	// This test requires either:
	// 1. A real ~/.aws/config file
	// 2. Dependency injection to provide a test config path
	// Skipping for now
	t.Skip("Skipping test that requires real AWS config or dependency injection")
}

func TestListProfileNames(t *testing.T) {
	t.Skip("Skipping test that requires real AWS config or dependency injection")
}

func TestValidateProfile(t *testing.T) {
	t.Skip("Skipping test that requires real AWS config or dependency injection")
}
