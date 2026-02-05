package databricks

import (
	"fmt"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"
)

// newTestClient creates a Client pointing at the given httptest server URL.
// It bypasses the normal auth flow by injecting a static token directly.
func newTestClient(serverURL string) *Client {
	return &Client{
		httpClient: http.DefaultClient,
		baseURL:    serverURL,
		token:      "test-token",
		profile:    "test-profile",
	}
}

// ---------------------------------------------------------------------------
// permissionRank
// ---------------------------------------------------------------------------

func TestPermissionRank(t *testing.T) {
	tests := []struct {
		permission string
		want       int
	}{
		{"CAN_VIEW", 1},
		{"CAN_QUERY", 2},
		{"CAN_MANAGE", 3},
		{"UNKNOWN", 0},
		{"", 0},
	}

	for _, tt := range tests {
		t.Run(tt.permission, func(t *testing.T) {
			got := permissionRank(tt.permission)
			if got != tt.want {
				t.Errorf("permissionRank(%q) = %d, want %d", tt.permission, got, tt.want)
			}
		})
	}
}

// ---------------------------------------------------------------------------
// principalMatches
// ---------------------------------------------------------------------------

func TestPrincipalMatches(t *testing.T) {
	tests := []struct {
		name      string
		principal string
		spName    string
		spAppID   string
		want      bool
	}{
		{"matches display name", "my-sp", "my-sp", "app-id-123", true},
		{"matches app ID", "app-id-123", "my-sp", "app-id-123", true},
		{"no match", "other-user", "my-sp", "app-id-123", false},
		{"empty principal", "", "my-sp", "app-id-123", false},
	}

	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			got := principalMatches(tt.principal, tt.spName, tt.spAppID)
			if got != tt.want {
				t.Errorf("principalMatches(%q, %q, %q) = %v, want %v",
					tt.principal, tt.spName, tt.spAppID, got, tt.want)
			}
		})
	}
}

// ---------------------------------------------------------------------------
// extractPrivileges
// ---------------------------------------------------------------------------

func TestExtractPrivileges(t *testing.T) {
	t.Run("valid privileges", func(t *testing.T) {
		input := []interface{}{"USE_CATALOG", "USE_SCHEMA", "SELECT"}
		result := extractPrivileges(input)
		if len(result) != 3 {
			t.Fatalf("expected 3 privileges, got %d", len(result))
		}
		if result[0] != "USE_CATALOG" || result[1] != "USE_SCHEMA" || result[2] != "SELECT" {
			t.Errorf("unexpected privileges: %v", result)
		}
	})

	t.Run("nil input", func(t *testing.T) {
		result := extractPrivileges(nil)
		if result != nil {
			t.Errorf("expected nil, got %v", result)
		}
	})

	t.Run("wrong type", func(t *testing.T) {
		result := extractPrivileges("not-a-slice")
		if result != nil {
			t.Errorf("expected nil, got %v", result)
		}
	})
}

// ---------------------------------------------------------------------------
// getServingEndpoints
// ---------------------------------------------------------------------------

func TestGetServingEndpoints(t *testing.T) {
	t.Run("SP is creator of an endpoint", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			switch r.URL.Path {
			case "/api/2.0/serving-endpoints":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"endpoints": [{
						"name": "my-endpoint",
						"creator": "test-sp-app-id",
						"state": {"ready": "READY", "config_update": "NOT_UPDATING"},
						"config": {
							"served_models": [{
								"model_name": "my-model",
								"model_version": "3",
								"name": "my-model-3",
								"workload_size": "Small",
								"scale_to_zero_enabled": true
							}]
						}
					}]
				}`))
			case "/api/2.0/permissions/serving-endpoints/my-endpoint":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"access_control_list": [{
						"service_principal_name": "test-sp-app-id",
						"all_permissions": [{"permission_level": "CAN_MANAGE"}]
					}]
				}`))
			default:
				w.WriteHeader(http.StatusNotFound)
			}
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		results, err := getServingEndpoints(client, "test-sp", "test-sp-app-id")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if len(results) != 1 {
			t.Fatalf("expected 1 endpoint, got %d", len(results))
		}

		ep := results[0]
		if ep["endpoint_name"] != "my-endpoint" {
			t.Errorf("expected endpoint_name 'my-endpoint', got %v", ep["endpoint_name"])
		}
		if ep["is_creator"] != true {
			t.Errorf("expected is_creator true, got %v", ep["is_creator"])
		}
		if ep["permission"] != "CAN_MANAGE" {
			t.Errorf("expected permission CAN_MANAGE, got %v", ep["permission"])
		}
		if ep["state"] != "READY" {
			t.Errorf("expected state READY, got %v", ep["state"])
		}

		// Check served models
		models, ok := ep["served_models"].([]map[string]interface{})
		if !ok || len(models) != 1 {
			t.Fatalf("expected 1 served model, got %v", ep["served_models"])
		}
		if models[0]["model_name"] != "my-model" {
			t.Errorf("expected model_name 'my-model', got %v", models[0]["model_name"])
		}
		if models[0]["scale_to_zero_enabled"] != true {
			t.Errorf("expected scale_to_zero_enabled true, got %v", models[0]["scale_to_zero_enabled"])
		}
	})

	t.Run("SP has CAN_QUERY but is not creator", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			switch r.URL.Path {
			case "/api/2.0/serving-endpoints":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"endpoints": [{
						"name": "shared-endpoint",
						"creator": "other-user",
						"state": {"ready": "READY"}
					}]
				}`))
			case "/api/2.0/permissions/serving-endpoints/shared-endpoint":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"access_control_list": [
						{
							"user_name": "test-sp",
							"all_permissions": [{"permission_level": "CAN_QUERY"}]
						},
						{
							"group_name": "admins",
							"all_permissions": [{"permission_level": "CAN_MANAGE"}]
						}
					]
				}`))
			default:
				w.WriteHeader(http.StatusNotFound)
			}
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		results, err := getServingEndpoints(client, "test-sp", "test-sp-app-id")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if len(results) != 1 {
			t.Fatalf("expected 1 endpoint, got %d", len(results))
		}

		ep := results[0]
		if ep["is_creator"] != false {
			t.Errorf("expected is_creator false")
		}
		if ep["permission"] != "CAN_QUERY" {
			t.Errorf("expected permission CAN_QUERY, got %v", ep["permission"])
		}
	})

	t.Run("SP has no access - endpoint filtered out", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			switch r.URL.Path {
			case "/api/2.0/serving-endpoints":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"endpoints": [{
						"name": "other-endpoint",
						"creator": "someone-else",
						"state": {"ready": "READY"}
					}]
				}`))
			case "/api/2.0/permissions/serving-endpoints/other-endpoint":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"access_control_list": [{
						"group_name": "admins",
						"all_permissions": [{"permission_level": "CAN_MANAGE"}]
					}]
				}`))
			default:
				w.WriteHeader(http.StatusNotFound)
			}
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		results, err := getServingEndpoints(client, "test-sp", "test-sp-app-id")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if len(results) != 0 {
			t.Errorf("expected 0 endpoints, got %d", len(results))
		}
	})

	t.Run("no serving endpoints in workspace", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusOK)
			w.Write([]byte(`{"endpoints": []}`))
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		results, err := getServingEndpoints(client, "test-sp", "test-sp-app-id")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if results != nil {
			t.Errorf("expected nil, got %v", results)
		}
	})

	t.Run("API error returns error", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusInternalServerError)
			w.Write([]byte(`{"error_code": "INTERNAL_ERROR", "message": "server error"}`))
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		_, err := getServingEndpoints(client, "test-sp", "test-sp-app-id")

		if err == nil {
			t.Error("expected error for API failure")
		}
	})

	t.Run("served_entities newer API format", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			switch r.URL.Path {
			case "/api/2.0/serving-endpoints":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"endpoints": [{
						"name": "entity-endpoint",
						"creator": "test-sp",
						"state": {"ready": "READY"},
						"config": {
							"served_entities": [{
								"entity_name": "my-entity",
								"entity_version": "1",
								"name": "my-entity-1",
								"workload_size": "Medium",
								"workload_type": "GPU_LARGE",
								"min_provisioned_throughput": 1000,
								"max_provisioned_throughput": 5000,
								"scale_to_zero_enabled": false
							}]
						}
					}]
				}`))
			case "/api/2.0/permissions/serving-endpoints/entity-endpoint":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{"access_control_list": []}`))
			default:
				w.WriteHeader(http.StatusNotFound)
			}
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		results, err := getServingEndpoints(client, "test-sp", "test-sp-app-id")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if len(results) != 1 {
			t.Fatalf("expected 1 endpoint (creator match), got %d", len(results))
		}

		entities, ok := results[0]["served_entities"].([]map[string]interface{})
		if !ok || len(entities) != 1 {
			t.Fatalf("expected 1 served entity, got %v", results[0]["served_entities"])
		}
		if entities[0]["entity_name"] != "my-entity" {
			t.Errorf("expected entity_name 'my-entity', got %v", entities[0]["entity_name"])
		}
		if entities[0]["workload_type"] != "GPU_LARGE" {
			t.Errorf("expected workload_type GPU_LARGE, got %v", entities[0]["workload_type"])
		}
		if entities[0]["min_provisioned_throughput"] != 1000 {
			t.Errorf("expected min_provisioned_throughput 1000, got %v", entities[0]["min_provisioned_throughput"])
		}
		if entities[0]["max_provisioned_throughput"] != 5000 {
			t.Errorf("expected max_provisioned_throughput 5000, got %v", entities[0]["max_provisioned_throughput"])
		}
		if entities[0]["scale_to_zero_enabled"] != false {
			t.Errorf("expected scale_to_zero_enabled false, got %v", entities[0]["scale_to_zero_enabled"])
		}
	})

	t.Run("permission checks run in parallel", func(t *testing.T) {
		var permissionRequests int64

		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if r.URL.Path == "/api/2.0/serving-endpoints" {
				// Return 5 endpoints owned by SP
				endpoints := `{"endpoints": [`
				for i := 0; i < 5; i++ {
					if i > 0 {
						endpoints += ","
					}
					endpoints += fmt.Sprintf(`{
						"name": "ep-%d",
						"creator": "test-sp",
						"state": {"ready": "READY"}
					}`, i)
				}
				endpoints += `]}`
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(endpoints))
				return
			}

			// Count permission API calls to verify they happen
			atomic.AddInt64(&permissionRequests, 1)
			w.WriteHeader(http.StatusOK)
			w.Write([]byte(`{"access_control_list": []}`))
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		results, err := getServingEndpoints(client, "test-sp", "test-sp-app-id")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if len(results) != 5 {
			t.Errorf("expected 5 endpoints, got %d", len(results))
		}

		// Verify all 5 permission checks were made
		if atomic.LoadInt64(&permissionRequests) != 5 {
			t.Errorf("expected 5 permission requests, got %d", atomic.LoadInt64(&permissionRequests))
		}
	})

	t.Run("highest permission wins when multiple found", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			switch r.URL.Path {
			case "/api/2.0/serving-endpoints":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"endpoints": [{
						"name": "multi-perm-ep",
						"creator": "other-user",
						"state": {"ready": "READY"}
					}]
				}`))
			case "/api/2.0/permissions/serving-endpoints/multi-perm-ep":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"access_control_list": [{
						"service_principal_name": "test-sp",
						"all_permissions": [
							{"permission_level": "CAN_VIEW"},
							{"permission_level": "CAN_MANAGE"},
							{"permission_level": "CAN_QUERY"}
						]
					}]
				}`))
			default:
				w.WriteHeader(http.StatusNotFound)
			}
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		results, err := getServingEndpoints(client, "test-sp", "test-sp-app-id")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if len(results) != 1 {
			t.Fatalf("expected 1 endpoint, got %d", len(results))
		}
		if results[0]["permission"] != "CAN_MANAGE" {
			t.Errorf("expected highest permission CAN_MANAGE, got %v", results[0]["permission"])
		}
	})

	t.Run("config_update shown when not NOT_UPDATING", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			switch r.URL.Path {
			case "/api/2.0/serving-endpoints":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"endpoints": [{
						"name": "updating-ep",
						"creator": "test-sp",
						"state": {"ready": "NOT_READY", "config_update": "IN_PROGRESS"}
					}]
				}`))
			case "/api/2.0/permissions/serving-endpoints/updating-ep":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{"access_control_list": []}`))
			default:
				w.WriteHeader(http.StatusNotFound)
			}
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		results, err := getServingEndpoints(client, "test-sp", "test-sp-app-id")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if len(results) != 1 {
			t.Fatalf("expected 1 endpoint, got %d", len(results))
		}
		if results[0]["state"] != "NOT_READY" {
			t.Errorf("expected state NOT_READY, got %v", results[0]["state"])
		}
		if results[0]["config_update"] != "IN_PROGRESS" {
			t.Errorf("expected config_update IN_PROGRESS, got %v", results[0]["config_update"])
		}
	})
}

// ---------------------------------------------------------------------------
// getSecretScopes (parallelized)
// ---------------------------------------------------------------------------

func TestGetSecretScopes(t *testing.T) {
	t.Run("finds scopes where SP has access", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			switch r.URL.Path {
			case "/api/2.0/secrets/scopes/list":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"scopes": [
						{"name": "scope-a", "backend_type": "DATABRICKS"},
						{"name": "scope-b", "backend_type": "DATABRICKS"},
						{"name": "scope-c", "backend_type": "DATABRICKS"}
					]
				}`))
			case "/api/2.0/secrets/acls/list":
				scope := r.URL.Query().Get("scope")
				switch scope {
				case "scope-a":
					w.WriteHeader(http.StatusOK)
					w.Write([]byte(`{"items": [{"principal": "test-sp", "permission": "READ"}]}`))
				case "scope-b":
					w.WriteHeader(http.StatusOK)
					w.Write([]byte(`{"items": [{"principal": "other-user", "permission": "MANAGE"}]}`))
				case "scope-c":
					w.WriteHeader(http.StatusOK)
					w.Write([]byte(`{"items": [{"principal": "test-sp", "permission": "WRITE"}]}`))
				}
			default:
				w.WriteHeader(http.StatusNotFound)
			}
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		results, err := getSecretScopes(client, "test-sp")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if len(results) != 2 {
			t.Fatalf("expected 2 matching scopes (scope-a, scope-c), got %d: %v", len(results), results)
		}

		// Since parallel execution, order isn't guaranteed — check both are present
		found := map[string]string{}
		for _, r := range results {
			name, _ := r["scope_name"].(string)
			perm, _ := r["permission"].(string)
			found[name] = perm
		}
		if found["scope-a"] != "READ" {
			t.Errorf("expected scope-a with READ, got %v", found["scope-a"])
		}
		if found["scope-c"] != "WRITE" {
			t.Errorf("expected scope-c with WRITE, got %v", found["scope-c"])
		}
	})

	t.Run("no scopes returns nil", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusOK)
			w.Write([]byte(`{}`))
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		results, err := getSecretScopes(client, "test-sp")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if results != nil {
			t.Errorf("expected nil, got %v", results)
		}
	})

	t.Run("ACL checks run in parallel", func(t *testing.T) {
		var aclRequests int64

		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			if r.URL.Path == "/api/2.0/secrets/scopes/list" {
				w.WriteHeader(http.StatusOK)
				scopes := `{"scopes": [`
				for i := 0; i < 10; i++ {
					if i > 0 {
						scopes += ","
					}
					scopes += fmt.Sprintf(`{"name": "scope-%d", "backend_type": "DATABRICKS"}`, i)
				}
				scopes += `]}`
				w.Write([]byte(scopes))
				return
			}

			if r.URL.Path == "/api/2.0/secrets/acls/list" {
				atomic.AddInt64(&aclRequests, 1)
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{"items": [{"principal": "other", "permission": "READ"}]}`))
				return
			}

			w.WriteHeader(http.StatusNotFound)
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		_, err := getSecretScopes(client, "test-sp")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}

		if atomic.LoadInt64(&aclRequests) != 10 {
			t.Errorf("expected 10 ACL requests, got %d", atomic.LoadInt64(&aclRequests))
		}
	})
}

// ---------------------------------------------------------------------------
// GetServicePrincipalReport (parallelized top-level)
// ---------------------------------------------------------------------------

func TestGetServicePrincipalReport(t *testing.T) {
	t.Run("collects all sections in parallel", func(t *testing.T) {
		// Track which API endpoints are called
		var apiCalls int64

		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			atomic.AddInt64(&apiCalls, 1)
			w.Header().Set("Content-Type", "application/json")

			switch r.URL.Path {
			// SCIM - service principal lookup
			case "/api/2.0/preview/scim/v2/ServicePrincipals":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"Resources": [{
						"id": "sp-123",
						"applicationId": "app-id-456",
						"displayName": "ctl-dev-us-east-1-hermes",
						"active": true
					}]
				}`))

			// Jobs API
			case "/api/2.1/jobs/list":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"jobs": [{
						"job_id": 100,
						"creator_user_name": "app-id-456",
						"run_as_user_name": "app-id-456",
						"settings": {"name": "test-job"}
					}]
				}`))
			case "/api/2.1/jobs/get":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"settings": {
						"name": "test-job",
						"tasks": [{
							"task_key": "main-task",
							"new_cluster": {"single_user_name": "app-id-456"}
						}]
					}
				}`))

			// Clusters API
			case "/api/2.0/clusters/list":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"clusters": [{
						"cluster_id": "cluster-1",
						"cluster_name": "test-cluster",
						"state": "RUNNING",
						"creator_user_name": "app-id-456"
					}]
				}`))

			// Secret scopes
			case "/api/2.0/secrets/scopes/list":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"scopes": [{"name": "my-scope", "backend_type": "DATABRICKS"}]
				}`))
			case "/api/2.0/secrets/acls/list":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"items": [{"principal": "ctl-dev-us-east-1-hermes", "permission": "READ"}]
				}`))

			// Unity Catalog
			case "/api/2.1/unity-catalog/catalogs":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{"catalogs": []}`))

			// Serving endpoints
			case "/api/2.0/serving-endpoints":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"endpoints": [{
						"name": "my-serving-ep",
						"creator": "app-id-456",
						"state": {"ready": "READY"},
						"config": {
							"served_models": [{
								"model_name": "model-a",
								"name": "model-a-v1",
								"model_version": "1",
								"workload_size": "Small"
							}]
						}
					}]
				}`))
			case "/api/2.0/permissions/serving-endpoints/my-serving-ep":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"access_control_list": [{
						"service_principal_name": "app-id-456",
						"all_permissions": [{"permission_level": "CAN_MANAGE"}]
					}]
				}`))

			default:
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{}`))
			}
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		report, err := GetServicePrincipalReport(client, "app-id-456", "")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}

		// Verify SP identity
		sp, ok := report["service_principal"].(map[string]interface{})
		if !ok {
			t.Fatal("missing service_principal in report")
		}
		if sp["displayName"] != "ctl-dev-us-east-1-hermes" {
			t.Errorf("unexpected displayName: %v", sp["displayName"])
		}

		// Verify jobs
		jobs, ok := report["jobs"].([]map[string]interface{})
		if !ok || len(jobs) != 1 {
			t.Errorf("expected 1 job, got %v", report["jobs"])
		}

		// Verify clusters
		clusters, ok := report["clusters"].([]map[string]interface{})
		if !ok || len(clusters) != 1 {
			t.Errorf("expected 1 cluster, got %v", report["clusters"])
		}

		// Verify secret scopes
		scopes, ok := report["secret_scopes"].([]map[string]interface{})
		if !ok || len(scopes) != 1 {
			t.Errorf("expected 1 secret scope, got %v", report["secret_scopes"])
		}

		// Verify serving endpoints
		endpoints, ok := report["serving_endpoints"].([]map[string]interface{})
		if !ok || len(endpoints) != 1 {
			t.Errorf("expected 1 serving endpoint, got %v", report["serving_endpoints"])
		} else {
			if endpoints[0]["endpoint_name"] != "my-serving-ep" {
				t.Errorf("unexpected endpoint name: %v", endpoints[0]["endpoint_name"])
			}
			if endpoints[0]["permission"] != "CAN_MANAGE" {
				t.Errorf("unexpected permission: %v", endpoints[0]["permission"])
			}
		}

		// Verify metadata
		if report["workspace_host"] != server.URL {
			t.Errorf("unexpected workspace_host: %v", report["workspace_host"])
		}
		if report["generated_at"] == nil {
			t.Error("missing generated_at timestamp")
		}
	})

	t.Run("SP not found returns error", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusOK)
			w.Write([]byte(`{"Resources": []}`))
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		_, err := GetServicePrincipalReport(client, "nonexistent", "")

		if err == nil {
			t.Error("expected error for non-existent SP")
		}
	})

	t.Run("graceful degradation when sections fail", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", "application/json")

			switch r.URL.Path {
			case "/api/2.0/preview/scim/v2/ServicePrincipals":
				w.WriteHeader(http.StatusOK)
				w.Write([]byte(`{
					"Resources": [{
						"id": "sp-1",
						"applicationId": "app-1",
						"displayName": "test-sp",
						"active": true
					}]
				}`))
			default:
				// All other APIs return 500 — simulates failures
				w.WriteHeader(http.StatusInternalServerError)
				w.Write([]byte(`{"error_code": "INTERNAL_ERROR", "message": "boom"}`))
			}
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		report, err := GetServicePrincipalReport(client, "app-1", "")

		// Should NOT return an error — sections fail gracefully
		if err != nil {
			t.Fatalf("expected no error (graceful degradation), got: %v", err)
		}

		// SP identity should still be present
		if report["service_principal"] == nil {
			t.Error("expected service_principal even when sections fail")
		}

		// Failed sections should not be present in the report
		if report["jobs"] != nil {
			t.Errorf("expected jobs to be absent on failure, got %v", report["jobs"])
		}
		if report["serving_endpoints"] != nil {
			t.Errorf("expected serving_endpoints to be absent on failure, got %v", report["serving_endpoints"])
		}
	})
}

// ---------------------------------------------------------------------------
// GetServicePrincipal
// ---------------------------------------------------------------------------

func TestGetServicePrincipal(t *testing.T) {
	t.Run("lookup by application ID", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			filter := r.URL.Query().Get("filter")
			if filter != `applicationId eq "test-app-id"` {
				t.Errorf("unexpected filter: %s", filter)
			}
			w.WriteHeader(http.StatusOK)
			w.Write([]byte(`{
				"Resources": [{
					"id": "123",
					"applicationId": "test-app-id",
					"displayName": "my-sp",
					"active": true
				}]
			}`))
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		sp, err := GetServicePrincipal(client, "test-app-id", "")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if sp["applicationId"] != "test-app-id" {
			t.Errorf("unexpected applicationId: %v", sp["applicationId"])
		}
	})

	t.Run("lookup by display name", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			filter := r.URL.Query().Get("filter")
			if filter != `displayName eq "my-sp"` {
				t.Errorf("unexpected filter: %s", filter)
			}
			w.WriteHeader(http.StatusOK)
			w.Write([]byte(`{
				"Resources": [{
					"id": "456",
					"applicationId": "app-456",
					"displayName": "my-sp",
					"active": true
				}]
			}`))
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		sp, err := GetServicePrincipal(client, "", "my-sp")

		if err != nil {
			t.Fatalf("unexpected error: %v", err)
		}
		if sp["displayName"] != "my-sp" {
			t.Errorf("unexpected displayName: %v", sp["displayName"])
		}
	})

	t.Run("both identifiers provided returns error", func(t *testing.T) {
		client := newTestClient("http://unused")
		_, err := GetServicePrincipal(client, "app-id", "display-name")

		if err == nil {
			t.Error("expected validation error")
		}
	})

	t.Run("neither identifier provided returns error", func(t *testing.T) {
		client := newTestClient("http://unused")
		_, err := GetServicePrincipal(client, "", "")

		if err == nil {
			t.Error("expected validation error")
		}
	})

	t.Run("not found returns error", func(t *testing.T) {
		server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(http.StatusOK)
			w.Write([]byte(`{"Resources": []}`))
		}))
		defer server.Close()

		client := newTestClient(server.URL)
		_, err := GetServicePrincipal(client, "nonexistent", "")

		if err == nil {
			t.Error("expected not found error")
		}
	})
}
