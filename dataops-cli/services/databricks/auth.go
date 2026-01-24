package databricks

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"net/http"
	"os/exec"
	"strings"
	"sync"
	"time"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// TokenCache stores tokens temporarily in memory
type TokenCache struct {
	mu     sync.RWMutex
	tokens map[string]*cachedToken
}

type cachedToken struct {
	token     string
	expiresAt time.Time
}

var (
	cache = &TokenCache{
		tokens: make(map[string]*cachedToken),
	}
	// Token cache duration (5 minutes)
	cacheDuration = 5 * time.Minute
)

// GetAuthToken retrieves an access token for a given Databricks profile
// It executes `databricks auth token --profile <profile>` and caches the result
func GetAuthToken(profile string) (string, error) {
	// Check cache first
	if token := cache.get(profile); token != "" {
		util.Debug("Using cached token for profile %s", profile)
		return token, nil
	}

	util.Debug("Obtaining new token for profile %s via databricks-cli", profile)

	// Execute databricks auth token command
	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()

	cmd := exec.CommandContext(ctx, "databricks", "auth", "token", "--profile", profile)

	var stdout, stderr bytes.Buffer
	cmd.Stdout = &stdout
	cmd.Stderr = &stderr

	err := cmd.Run()
	if err != nil {
		// Check if databricks CLI is installed
		if strings.Contains(err.Error(), "executable file not found") {
			return "", util.DatabricksError(
				"databricks CLI not found",
				fmt.Errorf("databricks command not found in PATH"),
			).WithSuggestion("Install databricks CLI: pip install databricks-cli")
		}

		// Authentication error
		stderrStr := stderr.String()
		if strings.Contains(stderrStr, "not configured") || strings.Contains(stderrStr, "no profile") {
			return "", util.AuthError(
				fmt.Sprintf("profile '%s' not configured", profile),
				fmt.Errorf("%s", stderrStr),
			)
		}

		return "", util.DatabricksError(
			fmt.Sprintf("failed to get auth token for profile '%s'", profile),
			fmt.Errorf("%s: %v", stderrStr, err),
		)
	}

	// Parse the token from stdout
	output := strings.TrimSpace(stdout.String())
	if output == "" {
		return "", util.DatabricksError(
			"received empty output from databricks-cli",
			nil,
		)
	}

	// Parse JSON response from databricks CLI
	var tokenResponse struct {
		AccessToken string `json:"access_token"`
		TokenType   string `json:"token_type"`
		Expiry      string `json:"expiry"`
		ExpiresIn   int    `json:"expires_in"`
	}

	if err := json.Unmarshal([]byte(output), &tokenResponse); err != nil {
		// If JSON parsing fails, try treating it as plain text (backward compatibility)
		util.Debug("Failed to parse JSON response, treating as plain text: %v", err)
		token := output
		if token == "" {
			return "", util.DatabricksError(
				"received empty token from databricks-cli",
				nil,
			)
		}
	} else {
		// Successfully parsed JSON, extract access_token
		if tokenResponse.AccessToken == "" {
			return "", util.DatabricksError(
				"received empty access_token from databricks-cli",
				nil,
			)
		}
		output = tokenResponse.AccessToken
	}

	// Cache the token
	cache.set(profile, output)
	util.Debug("Token obtained and cached for profile %s", profile)

	return output, nil
}

// AuthenticateProfile authenticates to a Databricks profile and returns the token
// This is a convenience wrapper around GetAuthToken with additional validation
func AuthenticateProfile(profile string) (string, error) {
	if profile == "" {
		return "", util.ValidationError("profile name cannot be empty", nil)
	}

	token, err := GetAuthToken(profile)
	if err != nil {
		return "", err
	}

	if len(token) < 10 {
		return "", util.DatabricksError(
			"received invalid token (too short)",
			nil,
		)
	}

	return token, nil
}

// CheckAuth validates that we can get a token for the given profile.
// This maintains backward compatibility with existing code.
func CheckAuth(profile string) error {
	_, err := GetAuthToken(profile)
	if err != nil {
		return fmt.Errorf("authentication failed for profile %q: %w", profile, err)
	}
	return nil
}

// ClearTokenCache clears the token cache for a specific profile or all profiles
func ClearTokenCache(profile string) {
	if profile == "" {
		cache.clear()
		util.Debug("Cleared all cached tokens")
	} else {
		cache.delete(profile)
		util.Debug("Cleared cached token for profile %s", profile)
	}
}

// TokenCache methods

func (tc *TokenCache) get(profile string) string {
	tc.mu.RLock()
	defer tc.mu.RUnlock()

	cached, exists := tc.tokens[profile]
	if !exists {
		return ""
	}

	// Check if token is expired
	if time.Now().After(cached.expiresAt) {
		return ""
	}

	return cached.token
}

func (tc *TokenCache) set(profile, token string) {
	tc.mu.Lock()
	defer tc.mu.Unlock()

	tc.tokens[profile] = &cachedToken{
		token:     token,
		expiresAt: time.Now().Add(cacheDuration),
	}
}

func (tc *TokenCache) delete(profile string) {
	tc.mu.Lock()
	defer tc.mu.Unlock()

	delete(tc.tokens, profile)
}

func (tc *TokenCache) clear() {
	tc.mu.Lock()
	defer tc.mu.Unlock()

	tc.tokens = make(map[string]*cachedToken)
}

// CheckDatabricksCLI verifies that the databricks CLI is installed and accessible
func CheckDatabricksCLI() error {
	cmd := exec.Command("databricks", "--version")
	err := cmd.Run()
	if err != nil {
		return util.DatabricksError(
			"databricks CLI not found or not working",
			err,
		).WithSuggestion("Install databricks CLI: pip install databricks-cli")
	}
	return nil
}

// ValidateDatabricksToken tests if a token is valid by making an API call to Databricks
// Returns nil if the token is valid, error if invalid or if the API call fails
func ValidateDatabricksToken(token, host string) error {
	if token == "" {
		return util.ValidationError("token cannot be empty", nil)
	}
	if host == "" {
		return util.ValidationError("host cannot be empty", nil)
	}

	// Ensure host has https:// prefix
	if !strings.HasPrefix(host, "https://") {
		host = "https://" + host
	}

	util.Debug("Validating token against Databricks host: %s", host)

	// Make a simple API call to test token validity
	// Using clusters/spark-versions as it's a basic endpoint that doesn't require special permissions
	apiURL := fmt.Sprintf("%s/api/2.0/clusters/spark-versions", host)

	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()

	req, err := http.NewRequestWithContext(ctx, "GET", apiURL, nil)
	if err != nil {
		return util.DatabricksError(
			"failed to create API request",
			err,
		)
	}

	req.Header.Set("Authorization", fmt.Sprintf("Bearer %s", token))
	req.Header.Set("Content-Type", "application/json")

	client := &http.Client{Timeout: 30 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return util.DatabricksError(
			"failed to connect to Databricks API",
			err,
		).WithSuggestion(fmt.Sprintf("Check network connectivity and host URL: %s", host))
	}
	defer resp.Body.Close()

	// Check HTTP status code
	if resp.StatusCode == 403 {
		return util.AuthError(
			"token is invalid or expired",
			fmt.Errorf("received 403 Forbidden from Databricks API"),
		).WithSuggestion("The token may have expired or been revoked. Generate a new token.")
	}

	if resp.StatusCode == 401 {
		return util.AuthError(
			"token authentication failed",
			fmt.Errorf("received 401 Unauthorized from Databricks API"),
		).WithSuggestion("Check that the token is correct and has not expired.")
	}

	if resp.StatusCode >= 400 {
		return util.DatabricksError(
			fmt.Sprintf("Databricks API returned error status: %d", resp.StatusCode),
			fmt.Errorf("unexpected response from Databricks API"),
		)
	}

	// If we get here, the token is valid (2xx response)
	util.Debug("Token validation successful - received %d status from Databricks API", resp.StatusCode)
	return nil
}
