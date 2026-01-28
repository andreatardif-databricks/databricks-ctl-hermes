package databricks

import (
	"context"
	"fmt"
	"net/http"
	"time"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// SCIMUser represents the response from the SCIM /Me endpoint
type SCIMUser struct {
	ID          string   `json:"id"`
	UserName    string   `json:"userName"`
	DisplayName string   `json:"displayName"`
	Active      bool     `json:"active"`
	Emails      []Email  `json:"emails"`
	Groups      []Group  `json:"groups"`
	Roles       []Role   `json:"roles"`
	Schemas     []string `json:"schemas"`
}

// Email represents an email in the SCIM response
type Email struct {
	Type    string `json:"type"`
	Value   string `json:"value"`
	Primary bool   `json:"primary"`
}

// Group represents a group membership in the SCIM response
type Group struct {
	Display string `json:"display"`
	Value   string `json:"value"`
	Ref     string `json:"$ref"`
}

// Role represents a role in the SCIM response
type Role struct {
	Value string `json:"value"`
}

// ValidationResult contains the result of token validation
type ValidationResult struct {
	Valid       bool
	UserName    string
	DisplayName string
	UserID      string
	IsActive    bool
	Email       string
	Groups      []string
	Roles       []string
	Error       error
}

// ValidateToken validates a Databricks token by calling the SCIM /Me endpoint
func ValidateToken(host, token string) (*ValidationResult, error) {
	if host == "" {
		return nil, util.ValidationError("host cannot be empty", nil)
	}
	if token == "" {
		return nil, util.ValidationError("token cannot be empty", nil)
	}

	util.Debug("Validating token for host: %s", host)

	// Create a temporary client with the provided token
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()

	// Build the SCIM /Me endpoint URL
	url := host + "/api/2.0/preview/scim/v2/Me"

	// Create HTTP request
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, url, nil)
	if err != nil {
		return nil, util.NetworkError("failed to create validation request", err)
	}

	// Set headers
	req.Header.Set("Authorization", "Bearer "+token)
	req.Header.Set("Accept", "application/json")

	// Execute request
	client := &http.Client{Timeout: 10 * time.Second}
	resp, err := client.Do(req)
	if err != nil {
		return &ValidationResult{
			Valid: false,
			Error: util.NetworkError("failed to validate token", err),
		}, nil
	}
	defer resp.Body.Close()

	// Check response status
	switch resp.StatusCode {
	case http.StatusOK:
		// Token is valid, parse the response
		var user SCIMUser

		// Create a temporary client just to use ParseJSONResponse
		tempClient := &Client{}
		if err := tempClient.ParseJSONResponse(resp, &user); err != nil {
			return &ValidationResult{
				Valid: false,
				Error: util.DatabricksError("failed to parse SCIM response", err),
			}, nil
		}

		// Extract groups
		groups := make([]string, len(user.Groups))
		for i, g := range user.Groups {
			groups[i] = g.Display
		}

		// Extract roles
		roles := make([]string, len(user.Roles))
		for i, r := range user.Roles {
			roles[i] = r.Value
		}

		// Extract primary email
		email := ""
		for _, e := range user.Emails {
			if e.Primary {
				email = e.Value
				break
			}
		}
		if email == "" && len(user.Emails) > 0 {
			email = user.Emails[0].Value
		}

		util.Debug("Token validated successfully for user: %s", user.UserName)

		return &ValidationResult{
			Valid:       true,
			UserName:    user.UserName,
			DisplayName: user.DisplayName,
			UserID:      user.ID,
			IsActive:    user.Active,
			Email:       email,
			Groups:      groups,
			Roles:       roles,
		}, nil

	case http.StatusUnauthorized:
		util.Debug("Token validation failed: 401 Unauthorized")
		return &ValidationResult{
			Valid: false,
			Error: util.InvalidTokenError("token is invalid or expired"),
		}, nil

	case http.StatusForbidden:
		util.Debug("Token validation failed: 403 Forbidden")
		return &ValidationResult{
			Valid: false,
			Error: util.PermissionError("token does not have permission to access SCIM API", nil),
		}, nil

	default:
		util.Debug("Token validation failed: HTTP %d", resp.StatusCode)
		return &ValidationResult{
			Valid: false,
			Error: util.DatabricksError(
				fmt.Sprintf("token validation failed with status %d", resp.StatusCode),
				fmt.Errorf("unexpected status code: %d", resp.StatusCode),
			),
		}, nil
	}
}

// ValidateProfileToken validates the token for a specific Databricks profile
func ValidateProfileToken(profile string) (*ValidationResult, error) {
	// Get profile configuration
	dbProfile, err := GetProfile(profile)
	if err != nil {
		return nil, util.ConfigError(
			fmt.Sprintf("failed to load profile '%s'", profile),
			err,
		)
	}

	// Get authentication token
	token, err := GetAuthToken(profile)
	if err != nil {
		return nil, err
	}

	// Validate the token
	return ValidateToken(dbProfile.Host, token)
}

// IsTokenValid is a convenience function that returns only the validity status
func IsTokenValid(host, token string) bool {
	result, err := ValidateToken(host, token)
	if err != nil {
		return false
	}
	return result.Valid
}

// IsProfileTokenValid checks if a profile's token is valid
func IsProfileTokenValid(profile string) bool {
	result, err := ValidateProfileToken(profile)
	if err != nil {
		return false
	}
	return result.Valid
}
