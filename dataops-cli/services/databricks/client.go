package databricks

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"net/http"
	"time"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// Client represents a Databricks HTTP client
type Client struct {
	httpClient *http.Client
	baseURL    string
	token      string
	profile    string
}

// ClientOption is a function that configures a Client
type ClientOption func(*Client)

// NewClient creates a new Databricks HTTP client
func NewClient(baseURL, profile string, opts ...ClientOption) (*Client, error) {
	if baseURL == "" {
		return nil, fmt.Errorf("baseURL cannot be empty")
	}
	if profile == "" {
		return nil, fmt.Errorf("profile cannot be empty")
	}

	// Get authentication token
	token, err := GetAuthToken(profile)
	if err != nil {
		return nil, err
	}

	client := &Client{
		httpClient: &http.Client{
			Timeout: 30 * time.Second,
		},
		baseURL: baseURL,
		token:   token,
		profile: profile,
	}

	// Apply options
	for _, opt := range opts {
		opt(client)
	}

	return client, nil
}

// WithTimeout sets a custom timeout for the HTTP client
func WithTimeout(timeout time.Duration) ClientOption {
	return func(c *Client) {
		c.httpClient.Timeout = timeout
	}
}

// WithHTTPClient sets a custom HTTP client
func WithHTTPClient(httpClient *http.Client) ClientOption {
	return func(c *Client) {
		c.httpClient = httpClient
	}
}

// DoRequest performs an HTTP request with proper headers and retry logic
func (c *Client) DoRequest(ctx context.Context, method, path string, body interface{}) (*http.Response, error) {
	var bodyReader io.Reader

	// Prepare request body if provided
	if body != nil {
		jsonBody, err := json.Marshal(body)
		if err != nil {
			return nil, fmt.Errorf("failed to marshal request body: %w", err)
		}
		bodyReader = bytes.NewReader(jsonBody)
		util.Debug("Request body: %s", string(jsonBody))
	}

	// Construct full URL
	url := c.baseURL + path
	util.Debug("Making %s request to: %s", method, url)

	// Create request
	req, err := http.NewRequestWithContext(ctx, method, url, bodyReader)
	if err != nil {
		return nil, fmt.Errorf("failed to create request: %w", err)
	}

	// Set headers
	req.Header.Set("Authorization", "Bearer "+c.token)
	req.Header.Set("Content-Type", "application/json")
	req.Header.Set("Accept", "application/json")

	// Execute request with retry logic
	return c.doRequestWithRetry(req)
}

// doRequestWithRetry executes an HTTP request with exponential backoff retry logic
func (c *Client) doRequestWithRetry(req *http.Request) (*http.Response, error) {
	maxRetries := 3
	baseDelay := 1 * time.Second

	var lastErr error

	for attempt := 0; attempt <= maxRetries; attempt++ {
		if attempt > 0 {
			// Calculate exponential backoff delay
			delay := baseDelay * time.Duration(1<<uint(attempt-1))
			util.Debug("Retry attempt %d/%d after %v", attempt, maxRetries, delay)
			time.Sleep(delay)
		}

		// Clone the request body if needed for retries
		var bodyBytes []byte
		if req.Body != nil && attempt > 0 {
			// For retries, we need to reset the body
			bodyBytes, _ = io.ReadAll(req.Body)
			req.Body = io.NopCloser(bytes.NewReader(bodyBytes))
		}

		// Execute the request
		resp, err := c.httpClient.Do(req)
		if err != nil {
			lastErr = err
			util.Debug("Request failed: %v", err)

			// Retry on network errors
			if isRetryableError(err) {
				continue
			}

			return nil, util.NetworkError(
				fmt.Sprintf("request to %s failed", req.URL.Path),
				err,
			)
		}

		// Check if response is retryable (5xx errors)
		if resp.StatusCode >= 500 && resp.StatusCode < 600 {
			lastErr = fmt.Errorf("server error: %d", resp.StatusCode)
			util.Debug("Server error %d, will retry", resp.StatusCode)
			resp.Body.Close()
			continue
		}

		// Check for rate limiting (429)
		if resp.StatusCode == http.StatusTooManyRequests {
			lastErr = fmt.Errorf("rate limited")
			util.Debug("Rate limited, will retry")
			resp.Body.Close()
			continue
		}

		// Success or non-retryable error
		util.Debug("Request completed with status: %d", resp.StatusCode)
		return resp, nil
	}

	// All retries exhausted
	return nil, util.NetworkError(
		fmt.Sprintf("request failed after %d retries", maxRetries),
		lastErr,
	)
}

// Get performs a GET request
func (c *Client) Get(ctx context.Context, path string) (*http.Response, error) {
	return c.DoRequest(ctx, http.MethodGet, path, nil)
}

// Post performs a POST request
func (c *Client) Post(ctx context.Context, path string, body interface{}) (*http.Response, error) {
	return c.DoRequest(ctx, http.MethodPost, path, body)
}

// Put performs a PUT request
func (c *Client) Put(ctx context.Context, path string, body interface{}) (*http.Response, error) {
	return c.DoRequest(ctx, http.MethodPut, path, body)
}

// Delete performs a DELETE request
func (c *Client) Delete(ctx context.Context, path string) (*http.Response, error) {
	return c.DoRequest(ctx, http.MethodDelete, path, nil)
}

// ParseJSONResponse parses a JSON response into the provided interface
func (c *Client) ParseJSONResponse(resp *http.Response, v interface{}) error {
	defer resp.Body.Close()

	// Read the response body
	bodyBytes, err := io.ReadAll(resp.Body)
	if err != nil {
		return fmt.Errorf("failed to read response body: %w", err)
	}

	util.Debug("Response body: %s", string(bodyBytes))

	// Check for error responses
	if resp.StatusCode >= 400 {
		// Try to parse error response
		var errorResp struct {
			ErrorCode string `json:"error_code"`
			Message   string `json:"message"`
			Details   string `json:"details"`
		}

		if err := json.Unmarshal(bodyBytes, &errorResp); err == nil && errorResp.Message != "" {
			return fmt.Errorf("API error [%s]: %s", errorResp.ErrorCode, errorResp.Message)
		}

		return fmt.Errorf("API request failed with status %d: %s", resp.StatusCode, string(bodyBytes))
	}

	// Parse successful response
	if err := json.Unmarshal(bodyBytes, v); err != nil {
		return fmt.Errorf("failed to parse response JSON: %w", err)
	}

	return nil
}

// isRetryableError checks if an error is retryable
func isRetryableError(err error) bool {
	if err == nil {
		return false
	}

	// Network timeout errors are retryable
	if err == context.DeadlineExceeded {
		return true
	}

	// Other network errors that might be transient
	errStr := err.Error()
	retryableErrors := []string{
		"connection refused",
		"connection reset",
		"timeout",
		"temporary failure",
		"no such host",
	}

	for _, retryable := range retryableErrors {
		if bytes.Contains([]byte(errStr), []byte(retryable)) {
			return true
		}
	}

	return false
}

// RefreshToken refreshes the authentication token for this client
func (c *Client) RefreshToken() error {
	// Clear cache to force new token retrieval
	ClearTokenCache(c.profile)

	token, err := GetAuthToken(c.profile)
	if err != nil {
		return err
	}

	c.token = token
	util.Debug("Token refreshed for profile %s", c.profile)

	return nil
}
