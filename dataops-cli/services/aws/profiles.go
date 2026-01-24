package aws

import (
	"fmt"
	"os"
	"strings"

	"github.com/CrisisTextLine/dataops-cli/services/util"
	"gopkg.in/ini.v1"
)

const (
	awsConfigFile = "~/.aws/config"
)

// Profile represents an AWS profile configuration
type Profile struct {
	Name         string
	Region       string
	Output       string
	SSOStartURL  string
	SSORegion    string
	SSOAccountID string
	SSORoleName  string
}

// IsSSO returns true if the profile uses SSO authentication
func (p *Profile) IsSSO() bool {
	return p.SSOStartURL != "" && p.SSOAccountID != "" && p.SSORoleName != ""
}

// LoadProfiles loads all AWS profiles from ~/.aws/config
func LoadProfiles() (map[string]*Profile, error) {
	configPath, err := expandPath(awsConfigFile)
	if err != nil {
		return nil, util.ConfigError("failed to expand AWS config path", err)
	}

	// Check if file exists
	if _, err := os.Stat(configPath); os.IsNotExist(err) {
		return nil, util.ConfigError(
			fmt.Sprintf("AWS config file not found at %s", configPath),
			err,
		).WithSuggestion("Configure AWS CLI first. Try: aws configure")
	}

	// Parse INI file
	cfg, err := ini.Load(configPath)
	if err != nil {
		return nil, util.ConfigError("failed to parse AWS config file", err)
	}

	// Iterate through all sections
	profiles := make(map[string]*Profile)
	for _, section := range cfg.Sections() {
		sectionName := section.Name()

		// Skip DEFAULT section
		if sectionName == "DEFAULT" {
			continue
		}

		// Section names can be "profile <name>" or just "<name>" for default profile
		// Extract profile name from section name
		profileName := strings.TrimPrefix(sectionName, "profile ")

		profile := &Profile{
			Name:         profileName,
			Region:       section.Key("region").String(),
			Output:       section.Key("output").String(),
			SSOStartURL:  section.Key("sso_start_url").String(),
			SSORegion:    section.Key("sso_region").String(),
			SSOAccountID: section.Key("sso_account_id").String(),
			SSORoleName:  section.Key("sso_role_name").String(),
		}

		profiles[profileName] = profile
	}

	if len(profiles) == 0 {
		return nil, util.ConfigError(
			fmt.Sprintf("no AWS profiles found in %s", configPath),
			nil,
		).WithSuggestion("Add at least one profile. Try: aws configure")
	}

	return profiles, nil
}

// GetProfile retrieves a specific AWS profile by name
func GetProfile(profileName string) (*Profile, error) {
	profiles, err := LoadProfiles()
	if err != nil {
		return nil, err
	}

	profile, exists := profiles[profileName]
	if !exists {
		return nil, util.NotFoundError("AWS profile", profileName).
			WithSuggestion(fmt.Sprintf("Check available profiles in %s", awsConfigFile))
	}

	return profile, nil
}

// ListProfileNames returns a list of all available AWS profile names
func ListProfileNames() ([]string, error) {
	profiles, err := LoadProfiles()
	if err != nil {
		return nil, err
	}

	names := make([]string, 0, len(profiles))
	for name := range profiles {
		names = append(names, name)
	}

	return names, nil
}

// ValidateProfile checks if an AWS profile exists and is properly configured
func ValidateProfile(profileName string) error {
	profile, err := GetProfile(profileName)
	if err != nil {
		return err
	}

	// For SSO profiles, all SSO fields should be present
	if profile.IsSSO() {
		if profile.SSOStartURL == "" || profile.SSOAccountID == "" || profile.SSORoleName == "" {
			return util.ConfigError(
				fmt.Sprintf("AWS profile '%s' has incomplete SSO configuration", profileName),
				nil,
			).WithSuggestion("Ensure sso_start_url, sso_account_id, and sso_role_name are all configured")
		}
	}

	return nil
}

// expandPath expands ~ to home directory
func expandPath(path string) (string, error) {
	if len(path) == 0 || path[0] != '~' {
		return path, nil
	}

	homeDir, err := os.UserHomeDir()
	if err != nil {
		return "", fmt.Errorf("failed to get user home directory: %w", err)
	}

	if len(path) == 1 {
		return homeDir, nil
	}

	// Join with filepath separator
	return homeDir + path[1:], nil
}
