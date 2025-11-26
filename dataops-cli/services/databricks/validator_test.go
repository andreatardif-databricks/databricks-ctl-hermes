package databricks

import (
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestValidateToken(t *testing.T) {
	t.Run("successful validation", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			// Verify request
			if r.URL.Path != "/api/2.0/preview/scim/v2/Me" {
				t.Errorf("unexpected path: %s", r.URL.Path)
			}
			if r.Header.Get("Authorization") != "Bearer test-token-12345" {
				t.Errorf("unexpected auth header: %s", r.Header.Get("Authorization"))
			}

			// Return successful response
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusOK)
			w.Write([]byte(`{
				"id": "123456",
				"userName": "service-principal-test",
				"displayName": "Test Service Principal",
				"active": true,
				"emails": [
					{"type": "work", "value": "sp@example.com", "primary": true}
				],
				"groups": [
					{"display": "admins", "value": "group-123"}
				],
				"roles": [
					{"value": "account_admin"}
				],
				"schemas": ["urn:ietf:params:scim:schemas:core:2.0:User"]
			}`))
		}))
		defer server.Close()

		result, err := ValidateToken(server.URL, "test-token-12345")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}

		if !result.Valid {
			t.Errorf("expected token to be valid")
		}

		if result.UserName != "service-principal-test" {
			t.Errorf("expected userName 'service-principal-test', got '%s'", result.UserName)
		}

		if result.DisplayName != "Test Service Principal" {
			t.Errorf("expected displayName 'Test Service Principal', got '%s'", result.DisplayName)
		}

		if result.UserID != "123456" {
			t.Errorf("expected userID '123456', got '%s'", result.UserID)
		}

		if !result.IsActive {
			t.Errorf("expected user to be active")
		}

		if result.Email != "sp@example.com" {
			t.Errorf("expected email 'sp@example.com', got '%s'", result.Email)
		}

		if len(result.Groups) != 1 || result.Groups[0] != "admins" {
			t.Errorf("unexpected groups: %v", result.Groups)
		}

		if len(result.Roles) != 1 || result.Roles[0] != "account_admin" {
			t.Errorf("unexpected roles: %v", result.Roles)
		}
	})

	t.Run("401 unauthorized", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusUnauthorized)
			w.Write([]byte(`{"error_code": "INVALID_TOKEN", "message": "Invalid token"}`))
		}))
		defer server.Close()

		result, err := ValidateToken(server.URL, "invalid-token")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}

		if result.Valid {
			t.Errorf("expected token to be invalid")
		}

		if result.Error == nil {
			t.Errorf("expected error to be set")
		}
	})

	t.Run("403 forbidden", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusForbidden)
			w.Write([]byte(`{"error_code": "PERMISSION_DENIED", "message": "Access denied"}`))
		}))
		defer server.Close()

		result, err := ValidateToken(server.URL, "no-permission-token")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}

		if result.Valid {
			t.Errorf("expected token to be invalid")
		}

		if result.Error == nil {
			t.Errorf("expected permission error to be set")
		}
	})

	t.Run("500 server error", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusInternalServerError)
			w.Write([]byte(`{"error_code": "INTERNAL_ERROR", "message": "Server error"}`))
		}))
		defer server.Close()

		result, err := ValidateToken(server.URL, "test-token")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}

		if result.Valid {
			t.Errorf("expected token to be invalid")
		}

		if result.Error == nil {
			t.Errorf("expected error to be set")
		}
	})

	t.Run("empty host", func(t *testing.T) {
		_, err := ValidateToken("", "test-token")

		if err == nil {
			t.Errorf("expected error for empty host")
		}
	})

	t.Run("empty token", func(t *testing.T) {
		_, err := ValidateToken("https://example.databricks.com", "")

		if err == nil {
			t.Errorf("expected error for empty token")
		}
	})

	t.Run("response without primary email", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusOK)
			w.Write([]byte(`{
				"id": "123456",
				"userName": "test-user",
				"displayName": "Test User",
				"active": true,
				"emails": [
					{"type": "work", "value": "user@example.com", "primary": false}
				],
				"groups": [],
				"roles": []
			}`))
		}))
		defer server.Close()

		result, err := ValidateToken(server.URL, "test-token")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}

		if !result.Valid {
			t.Errorf("expected token to be valid")
		}

		// Should use first email if no primary
		if result.Email != "user@example.com" {
			t.Errorf("expected first email to be used, got '%s'", result.Email)
		}
	})

	t.Run("response with no emails", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusOK)
			w.Write([]byte(`{
				"id": "123456",
				"userName": "service-principal",
				"displayName": "SP",
				"active": true,
				"emails": [],
				"groups": [],
				"roles": []
			}`))
		}))
		defer server.Close()

		result, err := ValidateToken(server.URL, "test-token")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}

		if !result.Valid {
			t.Errorf("expected token to be valid")
		}

		if result.Email != "" {
			t.Errorf("expected empty email, got '%s'", result.Email)
		}
	})
}

func TestIsTokenValid(t *testing.T) {
	t.Run("valid token returns true", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(http.StatusOK)
			w.Write([]byte(`{
				"id": "123",
				"userName": "test",
				"displayName": "Test",
				"active": true
			}`))
		}))
		defer server.Close()

		valid := IsTokenValid(server.URL, "test-token")

		if !valid {
			t.Errorf("expected token to be valid")
		}
	})

	t.Run("invalid token returns false", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusUnauthorized)
		}))
		defer server.Close()

		valid := IsTokenValid(server.URL, "invalid-token")

		if valid {
			t.Errorf("expected token to be invalid")
		}
	})

	t.Run("empty host returns false", func(t *testing.T) {
		valid := IsTokenValid("", "test-token")

		if valid {
			t.Errorf("expected false for empty host")
		}
	})
}

func TestIsProfileTokenValid(t *testing.T) {
	t.Run("non-existent profile returns false", func(t *testing.T) {
		valid := IsProfileTokenValid("non-existent-profile-xyz")

		if valid {
			t.Errorf("expected false for non-existent profile")
		}
	})
}
