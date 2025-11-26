package databricks

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"
)

// DBProfile stores host + auth_type for a profile
type DBProfile struct {
	Host     string
	AuthType string
}

// LoadConfig loads and parses ~/.databrickscfg
func LoadConfig() (map[string]DBProfile, error) {
	homeDir, err := os.UserHomeDir()
	if err != nil {
		return nil, fmt.Errorf("failed to get home directory: %w", err)
	}

	cfgPath := filepath.Join(homeDir, ".databrickscfg")

	data, err := os.ReadFile(cfgPath)
	if err != nil {
		return nil, fmt.Errorf("failed to read %s: %w", cfgPath, err)
	}

	lines := strings.Split(string(data), "\n")
	config := make(map[string]DBProfile)

	var currentProfile string
	for _, line := range lines {
		line = strings.TrimSpace(line)

		if line == "" || strings.HasPrefix(line, "#") {
			continue
		}

		// Section header [profile]
		if strings.HasPrefix(line, "[") && strings.HasSuffix(line, "]") {
			currentProfile = strings.Trim(line, "[]")
			config[currentProfile] = DBProfile{}
			continue
		}

		// key = value pairs
		if currentProfile != "" && strings.Contains(line, "=") {
			parts := strings.SplitN(line, "=", 2)
			key := strings.TrimSpace(parts[0])
			val := strings.TrimSpace(parts[1])

			profile := config[currentProfile]

			switch key {
			case "host":
				profile.Host = val
			case "auth_type":
				profile.AuthType = val
			}

			config[currentProfile] = profile
		}
	}

	return config, nil
}

// GetProfile returns a single profile by name
func GetProfile(name string) (*DBProfile, error) {
	cfg, err := LoadConfig()
	if err != nil {
		return nil, err
	}

	profile, ok := cfg[name]
	if !ok {
		return nil, fmt.Errorf("profile %q not found in ~/.databrickscfg", name)
	}

	if profile.Host == "" {
		return nil, fmt.Errorf("profile %q missing host in ~/.databrickscfg", name)
	}

	return &profile, nil
}

// GetProfileByHost finds the profile name that matches the given host
func GetProfileByHost(host string) (string, error) {
	cfg, err := LoadConfig()
	if err != nil {
		return "", err
	}

	// Normalize host (remove trailing slash, ensure https:// prefix)
	host = strings.TrimSuffix(host, "/")
	if !strings.HasPrefix(host, "https://") {
		host = "https://" + host
	}

	for profileName, profile := range cfg {
		profileHost := strings.TrimSuffix(profile.Host, "/")
		if profileHost == host {
			return profileName, nil
		}
	}

	return "", fmt.Errorf("no profile found for host %q in ~/.databrickscfg", host)
}
