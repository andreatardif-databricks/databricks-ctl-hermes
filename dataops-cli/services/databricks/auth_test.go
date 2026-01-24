package databricks

import (
	"testing"
	"time"
)

func TestTokenCache(t *testing.T) {
	// Clear cache before tests
	cache.clear()

	t.Run("set and get token", func(t *testing.T) {
		profile := "test-profile"
		token := "test-token-12345"

		cache.set(profile, token)
		retrieved := cache.get(profile)

		if retrieved != token {
			t.Errorf("expected token %s, got %s", token, retrieved)
		}
	})

	t.Run("get non-existent token", func(t *testing.T) {
		retrieved := cache.get("non-existent")
		if retrieved != "" {
			t.Errorf("expected empty string for non-existent token, got %s", retrieved)
		}
	})

	t.Run("token expiration", func(t *testing.T) {
		profile := "expiring-profile"
		token := "expiring-token"

		// Set a short cache duration for testing
		oldDuration := cacheDuration
		cacheDuration = 100 * time.Millisecond
		defer func() { cacheDuration = oldDuration }()

		cache.set(profile, token)

		// Verify token exists immediately
		if retrieved := cache.get(profile); retrieved != token {
			t.Errorf("expected token immediately after set")
		}

		// Wait for expiration
		time.Sleep(150 * time.Millisecond)

		// Verify token is expired
		if retrieved := cache.get(profile); retrieved != "" {
			t.Errorf("expected empty string after expiration, got %s", retrieved)
		}
	})

	t.Run("delete token", func(t *testing.T) {
		profile := "delete-profile"
		token := "delete-token"

		cache.set(profile, token)
		cache.delete(profile)

		retrieved := cache.get(profile)
		if retrieved != "" {
			t.Errorf("expected empty string after delete, got %s", retrieved)
		}
	})

	t.Run("clear all tokens", func(t *testing.T) {
		cache.set("profile1", "token1")
		cache.set("profile2", "token2")
		cache.set("profile3", "token3")

		cache.clear()

		if cache.get("profile1") != "" || cache.get("profile2") != "" || cache.get("profile3") != "" {
			t.Errorf("expected all tokens to be cleared")
		}
	})
}

func TestClearTokenCache(t *testing.T) {
	t.Run("clear specific profile", func(t *testing.T) {
		cache.clear()
		cache.set("profile1", "token1")
		cache.set("profile2", "token2")

		ClearTokenCache("profile1")

		if cache.get("profile1") != "" {
			t.Errorf("expected profile1 token to be cleared")
		}
		if cache.get("profile2") == "" {
			t.Errorf("expected profile2 token to remain")
		}
	})

	t.Run("clear all profiles", func(t *testing.T) {
		cache.clear()
		cache.set("profile1", "token1")
		cache.set("profile2", "token2")

		ClearTokenCache("")

		if cache.get("profile1") != "" || cache.get("profile2") != "" {
			t.Errorf("expected all tokens to be cleared")
		}
	})
}

func TestAuthenticateProfile(t *testing.T) {
	t.Run("empty profile name", func(t *testing.T) {
		_, err := AuthenticateProfile("")
		if err == nil {
			t.Errorf("expected error for empty profile name")
		}
	})
}
