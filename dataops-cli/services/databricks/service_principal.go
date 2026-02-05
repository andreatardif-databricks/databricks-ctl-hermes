package databricks

import (
	"context"
	"fmt"
	"net/url"
	"strings"
	"sync"
	"time"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// Helper functions to reduce code duplication

func extractPrivileges(privs interface{}) []string {
	privileges, ok := privs.([]interface{})
	if !ok {
		return nil
	}
	var result []string
	for _, p := range privileges {
		result = append(result, fmt.Sprintf("%v", p))
	}
	return result
}

func principalMatches(principal, spName, spAppID string) bool {
	return principal == spName || principal == spAppID
}

// GetServicePrincipal retrieves a service principal by application ID or display name
func GetServicePrincipal(client *Client, applicationID, displayName string) (map[string]interface{}, error) {
	// Validate input
	if applicationID == "" && displayName == "" {
		return nil, util.ValidationError("either application ID or display name must be provided", nil)
	}
	if applicationID != "" && displayName != "" {
		return nil, util.ValidationError("provide only one of application ID or display name", nil)
	}

	// Build SCIM filter
	var filter string
	if applicationID != "" {
		filter = fmt.Sprintf("applicationId eq \"%s\"", applicationID)
	} else {
		filter = fmt.Sprintf("displayName eq \"%s\"", displayName)
	}

	// Query SCIM API
	path := fmt.Sprintf("/api/2.0/preview/scim/v2/ServicePrincipals?filter=%s", url.QueryEscape(filter))
	resp, err := client.Get(context.Background(), path)
	if err != nil {
		return nil, util.DatabricksError("failed to query service principal", err)
	}

	var result map[string]interface{}
	if err := client.ParseJSONResponse(resp, &result); err != nil {
		return nil, util.DatabricksError("failed to parse response", err)
	}

	// Check if found
	resources, ok := result["Resources"].([]interface{})
	if !ok || len(resources) == 0 {
		return nil, util.NotFoundError("service principal", filter)
	}

	return resources[0].(map[string]interface{}), nil
}

// GetServicePrincipalReport generates a report with jobs, clusters, and secret scopes
func GetServicePrincipalReport(client *Client, applicationID, displayName string) (map[string]interface{}, error) {
	// Get service principal
	sp, err := GetServicePrincipal(client, applicationID, displayName)
	if err != nil {
		return nil, err
	}

	spName := sp["displayName"].(string)
	spAppID := sp["applicationId"].(string)
	spID := sp["id"].(string)

	report := map[string]interface{}{
		"service_principal": sp,
		"workspace_host":    client.baseURL,
		"generated_at":      util.GetCurrentTimestamp(),
	}

	// Collect all report sections concurrently since they are independent API calls.
	// Uses a mutex to safely write into the shared report map.
	var mu sync.Mutex
	var wg sync.WaitGroup

	wg.Add(7)

	// Get jobs - pass both name and app ID since run_as can be either
	go func() {
		defer wg.Done()
		jobs, _ := getJobs(client, spName, spAppID)
		if jobs != nil {
			mu.Lock()
			report["jobs"] = jobs
			mu.Unlock()
		}
	}()

	// Get clusters
	go func() {
		defer wg.Done()
		clusters, _ := getClusters(client, spName, spAppID)
		if clusters != nil {
			mu.Lock()
			report["clusters"] = clusters
			mu.Unlock()
		}
	}()

	// Get secret scopes
	go func() {
		defer wg.Done()
		scopes, _ := getSecretScopes(client, spName)
		if scopes != nil {
			mu.Lock()
			report["secret_scopes"] = scopes
			mu.Unlock()
		}
	}()

	// Get catalog grants (Unity Catalog permissions)
	go func() {
		defer wg.Done()
		grants, _ := getCatalogGrants(client, spName, spAppID)
		if grants != nil {
			mu.Lock()
			report["catalog_grants"] = grants
			mu.Unlock()
		}
	}()

	// Get serving endpoint permissions
	go func() {
		defer wg.Done()
		servingEndpoints, _ := getServingEndpoints(client, spName, spAppID)
		if servingEndpoints != nil {
			mu.Lock()
			report["serving_endpoints"] = servingEndpoints
			mu.Unlock()
		}
	}()

	// Get OAuth tokens for expiry warnings
	go func() {
		defer wg.Done()
		tokens, _ := getOAuthTokens(client, spID)
		if tokens != nil {
			mu.Lock()
			report["oauth_tokens"] = tokens
			mu.Unlock()
		}
	}()

	// Get recent job runs for failure analysis
	go func() {
		defer wg.Done()
		recentRuns, _ := getRecentJobRuns(client, spName, spAppID)
		if recentRuns != nil {
			mu.Lock()
			report["recent_job_runs"] = recentRuns
			mu.Unlock()
		}
	}()

	wg.Wait()

	return report, nil
}

func getJobs(client *Client, spName, spAppID string) ([]map[string]interface{}, error) {
	resp, err := client.Get(context.Background(), "/api/2.1/jobs/list")
	if err != nil {
		util.Debug("Failed to get jobs: %v", err)
		return nil, err
	}

	var result map[string]interface{}
	if err := client.ParseJSONResponse(resp, &result); err != nil {
		util.Debug("Failed to parse jobs response: %v", err)
		return nil, err
	}

	util.Debug("Jobs API response: %+v", result)

	jobs, ok := result["jobs"].([]interface{})
	if !ok || len(jobs) == 0 {
		util.Debug("No jobs found in response")
		return nil, nil
	}

	var filtered []map[string]interface{}
	for _, job := range jobs {
		j, ok := job.(map[string]interface{})
		if !ok {
			continue
		}

		settings, ok := j["settings"].(map[string]interface{})
		if !ok {
			continue
		}

		// creator_user_name and run_as_user_name are at the job level, not in settings
		creator, _ := j["creator_user_name"].(string)
		runAs, _ := j["run_as_user_name"].(string)

		// Check if creator or run_as matches either the display name OR application ID
		if principalMatches(creator, spName, spAppID) || principalMatches(runAs, spName, spAppID) {
			jobID := j["job_id"]
			jobInfo := map[string]interface{}{
				"job_id":  jobID,
				"name":    settings["name"],
				"creator": creator,
				"run_as":  runAs,
			}

			// Fetch detailed job information to get cluster configurations
			clusterInfo := getJobClusterInfo(client, jobID)
			if clusterInfo != nil {
				jobInfo["cluster_info"] = clusterInfo
			}

			filtered = append(filtered, jobInfo)
		}
	}

	util.Debug("Found %d jobs for service principal", len(filtered))
	return filtered, nil
}

// getJobClusterInfo fetches cluster configuration details for a job
func getJobClusterInfo(client *Client, jobID interface{}) []map[string]interface{} {
	// Convert job ID to float64 first to handle both int and float types, then format as integer
	var jobIDStr string
	switch v := jobID.(type) {
	case float64:
		jobIDStr = fmt.Sprintf("%.0f", v)
	case int, int64:
		jobIDStr = fmt.Sprintf("%d", v)
	default:
		jobIDStr = fmt.Sprintf("%v", v)
	}

	path := fmt.Sprintf("/api/2.1/jobs/get?job_id=%s", jobIDStr)
	resp, err := client.Get(context.Background(), path)
	if err != nil {
		util.Debug("Failed to get job details for job %v: %v", jobID, err)
		return nil
	}

	var jobDetails map[string]interface{}
	if err := client.ParseJSONResponse(resp, &jobDetails); err != nil {
		util.Debug("Failed to parse job details for job %v: %v", jobID, err)
		return nil
	}

	settings, ok := jobDetails["settings"].(map[string]interface{})
	if !ok {
		util.Debug("No settings found for job %v", jobID)
		return nil
	}

	util.Debug("Job %v settings: %+v", jobID, settings)

	var clusterConfigs []map[string]interface{}

	// Check for tasks (multi-task jobs)
	if tasks, ok := settings["tasks"].([]interface{}); ok {
		util.Debug("Found %d tasks for job %v", len(tasks), jobID)
		for _, task := range tasks {
			t, ok := task.(map[string]interface{})
			if !ok {
				continue
			}

			taskName, _ := t["task_key"].(string)
			util.Debug("Extracting cluster config for task %s", taskName)
			clusterConfig := extractClusterConfig(t, taskName)
			if clusterConfig != nil {
				util.Debug("Found cluster config: %+v", clusterConfig)
				clusterConfigs = append(clusterConfigs, clusterConfig)
			} else {
				util.Debug("No cluster config found for task %s", taskName)
			}
		}
	} else {
		util.Debug("No tasks found for job %v, checking legacy format", jobID)
	}

	// Check for legacy single-task job configuration
	if len(clusterConfigs) == 0 {
		clusterConfig := extractClusterConfig(settings, "default")
		if clusterConfig != nil {
			clusterConfigs = append(clusterConfigs, clusterConfig)
		}
	}

	return clusterConfigs
}

// extractClusterConfig extracts cluster configuration from a task or job settings
func extractClusterConfig(config map[string]interface{}, taskName string) map[string]interface{} {
	clusterInfo := map[string]interface{}{
		"task": taskName,
	}

	// Check for new_cluster (job creates its own cluster)
	if newCluster, ok := config["new_cluster"].(map[string]interface{}); ok {
		clusterInfo["type"] = "new_cluster"
		if singleUser, ok := newCluster["single_user_name"].(string); ok {
			clusterInfo["single_user_name"] = singleUser
		}
		if runAs, ok := newCluster["run_as_user_name"].(string); ok {
			clusterInfo["run_as_user_name"] = runAs
		}
		return clusterInfo
	}

	// Check for existing_cluster_id (job uses an existing cluster)
	if existingClusterID, ok := config["existing_cluster_id"].(string); ok {
		clusterInfo["type"] = "existing_cluster"
		clusterInfo["cluster_id"] = existingClusterID
		return clusterInfo
	}

	// Check for job_cluster_key (references a shared job cluster definition)
	if jobClusterKey, ok := config["job_cluster_key"].(string); ok {
		clusterInfo["type"] = "job_cluster"
		clusterInfo["job_cluster_key"] = jobClusterKey
		return clusterInfo
	}

	return nil
}

func getClusters(client *Client, spName, spAppID string) ([]map[string]interface{}, error) {
	resp, err := client.Get(context.Background(), "/api/2.0/clusters/list")
	if err != nil {
		return nil, err
	}

	var result map[string]interface{}
	if err := client.ParseJSONResponse(resp, &result); err != nil {
		return nil, err
	}

	clusters, ok := result["clusters"].([]interface{})
	if !ok {
		return nil, nil
	}

	util.Debug("Found %d clusters in workspace", len(clusters))

	var filtered []map[string]interface{}
	for _, cluster := range clusters {
		c := cluster.(map[string]interface{})
		creator, _ := c["creator_user_name"].(string)

		// Check for single_user_name (common for Single User clusters)
		// and run_as_user_name (less common for clusters but good to check)
		singleUser, _ := c["single_user_name"].(string)
		runAs, _ := c["run_as_user_name"].(string)

		// Debug log for potential matches
		if strings.Contains(creator, "hermes") || strings.Contains(singleUser, "hermes") || strings.Contains(runAs, "hermes") {
			util.Debug("Checking cluster %s (%s): creator=%s, singleUser=%s, runAs=%s", c["cluster_name"], c["cluster_id"], creator, singleUser, runAs)
			util.Debug("  Comparing against: spName=%s, spAppID=%s", spName, spAppID)
		}

		if principalMatches(creator, spName, spAppID) ||
			principalMatches(singleUser, spName, spAppID) ||
			principalMatches(runAs, spName, spAppID) {

			// Determine the effective user for display
			effectiveUser := creator
			if principalMatches(singleUser, spName, spAppID) {
				effectiveUser = singleUser
			} else if principalMatches(runAs, spName, spAppID) {
				effectiveUser = runAs
			}

			filtered = append(filtered, map[string]interface{}{
				"cluster_id":   c["cluster_id"],
				"cluster_name": c["cluster_name"],
				"state":        c["state"],
				"creator":      creator,
				"run_as":       effectiveUser,
			})
		}
	}

	util.Debug("Filtered down to %d clusters for service principal", len(filtered))
	return filtered, nil
}

func getSecretScopes(client *Client, spName string) ([]map[string]interface{}, error) {
	resp, err := client.Get(context.Background(), "/api/2.0/secrets/scopes/list")
	if err != nil {
		return nil, err
	}

	var result map[string]interface{}
	if err := client.ParseJSONResponse(resp, &result); err != nil {
		return nil, err
	}

	scopes, ok := result["scopes"].([]interface{})
	if !ok {
		return nil, nil
	}

	// Check ACLs for each scope concurrently using ParallelExecutor
	executor := util.NewParallelExecutor[map[string]interface{}](0)

	scopeItems := make([]interface{}, len(scopes))
	for i, s := range scopes {
		scopeItems[i] = s
	}

	results := executor.Execute(scopeItems, func(item interface{}) map[string]interface{} {
		s, ok := item.(map[string]interface{})
		if !ok {
			return nil
		}

		scopeName, _ := s["name"].(string)
		if scopeName == "" {
			return nil
		}

		// Check ACLs
		aclPath := fmt.Sprintf("/api/2.0/secrets/acls/list?scope=%s", url.QueryEscape(scopeName))
		aclResp, err := client.Get(context.Background(), aclPath)
		if err != nil {
			return nil
		}

		var aclResult map[string]interface{}
		if err := client.ParseJSONResponse(aclResp, &aclResult); err != nil {
			return nil
		}

		items, ok := aclResult["items"].([]interface{})
		if !ok {
			return nil
		}

		for _, item := range items {
			acl, ok := item.(map[string]interface{})
			if !ok {
				continue
			}
			principal, _ := acl["principal"].(string)
			if principal == spName {
				return map[string]interface{}{
					"scope_name":   scopeName,
					"backend_type": s["backend_type"],
					"permission":   acl["permission"],
				}
			}
		}
		return nil
	})

	// Collect non-nil results
	var filtered []map[string]interface{}
	for _, r := range results {
		if r != nil {
			filtered = append(filtered, r)
		}
	}

	return filtered, nil
}

func getCatalogGrants(client *Client, spName, spAppID string) ([]map[string]interface{}, error) {
	// Get all catalogs
	catalogsResp, err := client.Get(context.Background(), "/api/2.1/unity-catalog/catalogs")
	if err != nil {
		util.Debug("Failed to get catalogs (might not have Unity Catalog): %v", err)
		return nil, nil
	}

	var catalogsResult map[string]interface{}
	if err := client.ParseJSONResponse(catalogsResp, &catalogsResult); err != nil {
		util.Debug("Failed to parse catalogs response: %v", err)
		return nil, nil
	}

	catalogs, ok := catalogsResult["catalogs"].([]interface{})
	if !ok || len(catalogs) == 0 {
		util.Debug("No catalogs found")
		return nil, nil
	}

	// Filter catalogs - only check those containing the profile identifier
	// Extract profile identifier from spName (e.g., "ctl-external-contractors" from full name)
	// Note: Catalog names use underscores, SP names use hyphens
	var profileIdentifier string
	parts := strings.Split(spName, "-")
	if len(parts) >= 3 {
		// Take first 3 parts as profile identifier (e.g., "ctl-external-contractors")
		profileIdentifier = strings.Join(parts[:3], "-")
	}

	var relevantCatalogs []string
	for _, catalog := range catalogs {
		c, ok := catalog.(map[string]interface{})
		if !ok {
			continue
		}

		catalogName, _ := c["name"].(string)
		if catalogName == "" {
			continue
		}

		// Skip system catalogs
		if catalogName == "system" || catalogName == "samples" {
			continue
		}

		// If we have a profile identifier, only check catalogs containing it
		// Convert both to same format (replace hyphens with underscores) for comparison
		if profileIdentifier != "" {
			normalizedProfile := strings.ReplaceAll(profileIdentifier, "-", "_")
			if !strings.Contains(catalogName, normalizedProfile) {
				util.Debug("Skipping catalog %s (doesn't match profile %s)", catalogName, profileIdentifier)
				continue
			}
		}

		relevantCatalogs = append(relevantCatalogs, catalogName)
	}

	util.Debug("Checking %d relevant catalogs (filtered from %d total)", len(relevantCatalogs), len(catalogs))

	// Use ParallelExecutor to check catalogs concurrently
	// Create executor with no concurrency limit (0) since we already filtered the list
	executor := util.NewParallelExecutor[[]map[string]interface{}](0)

	// Convert string slice to interface slice for the executor
	catalogItems := make([]interface{}, len(relevantCatalogs))
	for i, c := range relevantCatalogs {
		catalogItems[i] = c
	}

	results := executor.Execute(catalogItems, func(item interface{}) []map[string]interface{} {
		catName := item.(string)
		return checkCatalogAndSchemas(client, catName, spName, spAppID)
	})

	// Collect results
	var allGrants []map[string]interface{}
	for _, grants := range results {
		if grants != nil {
			allGrants = append(allGrants, grants...)
		}
	}

	util.Debug("Found %d catalog/schema grants", len(allGrants))
	return allGrants, nil
}

// getServingEndpoints retrieves serving endpoints and checks permissions for the service principal.
// It lists all serving endpoints, then checks the permissions (ACLs) on each endpoint to find
// entries matching the SP by display name or application ID.
// For each endpoint, it also captures the creator, served models (with model name, version,
// workload size/type, and scale-to-zero config), and the endpoint state.
func getServingEndpoints(client *Client, spName, spAppID string) ([]map[string]interface{}, error) {
	// List all serving endpoints
	resp, err := client.Get(context.Background(), "/api/2.0/serving-endpoints")
	if err != nil {
		util.Debug("Failed to list serving endpoints: %v", err)
		return nil, err
	}

	var result map[string]interface{}
	if err := client.ParseJSONResponse(resp, &result); err != nil {
		util.Debug("Failed to parse serving endpoints response: %v", err)
		return nil, err
	}

	endpoints, ok := result["endpoints"].([]interface{})
	if !ok || len(endpoints) == 0 {
		util.Debug("No serving endpoints found")
		return nil, nil
	}

	util.Debug("Found %d serving endpoints in workspace", len(endpoints))

	// Use ParallelExecutor for concurrent permission checks
	executor := util.NewParallelExecutor[map[string]interface{}](0)

	endpointItems := make([]interface{}, len(endpoints))
	for i, ep := range endpoints {
		endpointItems[i] = ep
	}

	results := executor.Execute(endpointItems, func(item interface{}) map[string]interface{} {
		ep, ok := item.(map[string]interface{})
		if !ok {
			return nil
		}

		endpointName, _ := ep["name"].(string)
		creator, _ := ep["creator"].(string)

		// Determine if this SP is the creator
		isCreator := principalMatches(creator, spName, spAppID)

		// Check permissions on this endpoint
		permPath := fmt.Sprintf("/api/2.0/permissions/serving-endpoints/%s", url.QueryEscape(endpointName))
		permResp, err := client.Get(context.Background(), permPath)

		var spPermission string
		if err == nil {
			var permResult map[string]interface{}
			if err := client.ParseJSONResponse(permResp, &permResult); err == nil {
				if acls, ok := permResult["access_control_list"].([]interface{}); ok {
					for _, acl := range acls {
						aclMap, ok := acl.(map[string]interface{})
						if !ok {
							continue
						}

						// Check if this ACL entry matches our SP
						// ACL entries can have service_principal_name or user_name
						principal := ""
						principalType := ""
						if spn, ok := aclMap["service_principal_name"].(string); ok {
							principal = spn
							principalType = "service_principal_name"
						} else if un, ok := aclMap["user_name"].(string); ok {
							principal = un
							principalType = "user_name"
						} else if gn, ok := aclMap["group_name"].(string); ok {
							// Skip group entries - we're looking for direct SP grants
							_ = gn
							continue
						}

						if principalMatches(principal, spName, spAppID) {
							util.Debug("Found permission match for SP on endpoint %s (matched via %s=%s)", endpointName, principalType, principal)

							// Extract the highest permission from all_permissions
							if allPerms, ok := aclMap["all_permissions"].([]interface{}); ok {
								for _, perm := range allPerms {
									permMap, ok := perm.(map[string]interface{})
									if !ok {
										continue
									}
									if permLevel, ok := permMap["permission_level"].(string); ok {
										// Keep the highest permission found
										if spPermission == "" || permissionRank(permLevel) > permissionRank(spPermission) {
											spPermission = permLevel
										}
									}
								}
							}
							break
						}
					}
				}
			}
		} else {
			util.Debug("Failed to get permissions for endpoint %s: %v", endpointName, err)
		}

		// Only include this endpoint if the SP has access (is creator or has explicit permissions)
		if !isCreator && spPermission == "" {
			return nil
		}

		// Build endpoint info
		endpointInfo := map[string]interface{}{
			"endpoint_name": endpointName,
			"creator":       creator,
			"is_creator":    isCreator,
		}

		if spPermission != "" {
			endpointInfo["permission"] = spPermission
		}

		// Extract state
		if state, ok := ep["state"].(map[string]interface{}); ok {
			if ready, ok := state["ready"].(string); ok {
				endpointInfo["state"] = ready
			}
			if configUpdate, ok := state["config_update"].(string); ok && configUpdate != "" {
				endpointInfo["config_update"] = configUpdate
			}
		}

		// Extract served models from the active config
		if config, ok := ep["config"].(map[string]interface{}); ok {
			if servedModels, ok := config["served_models"].([]interface{}); ok && len(servedModels) > 0 {
				var models []map[string]interface{}
				for _, sm := range servedModels {
					model, ok := sm.(map[string]interface{})
					if !ok {
						continue
					}

					modelInfo := map[string]interface{}{}

					if name, ok := model["model_name"].(string); ok {
						modelInfo["model_name"] = name
					}
					if version, ok := model["model_version"].(string); ok {
						modelInfo["model_version"] = version
					}
					if name, ok := model["name"].(string); ok {
						modelInfo["served_model_name"] = name
					}

					// Workload sizing
					if ws, ok := model["workload_size"].(string); ok {
						modelInfo["workload_size"] = ws
					}
					if wt, ok := model["workload_type"].(string); ok && wt != "" {
						modelInfo["workload_type"] = wt
					}

					// Throughput-based scaling
					if minThroughput, ok := model["min_provisioned_throughput"].(float64); ok && minThroughput > 0 {
						modelInfo["min_provisioned_throughput"] = int(minThroughput)
					}
					if maxThroughput, ok := model["max_provisioned_throughput"].(float64); ok && maxThroughput > 0 {
						modelInfo["max_provisioned_throughput"] = int(maxThroughput)
					}

					// Scale to zero
					if scaleToZero, ok := model["scale_to_zero_enabled"].(bool); ok {
						modelInfo["scale_to_zero_enabled"] = scaleToZero
					}

					models = append(models, modelInfo)
				}
				if len(models) > 0 {
					endpointInfo["served_models"] = models
				}
			}

			// Also check served_entities (newer API format)
			if servedEntities, ok := config["served_entities"].([]interface{}); ok && len(servedEntities) > 0 {
				var entities []map[string]interface{}
				for _, se := range servedEntities {
					entity, ok := se.(map[string]interface{})
					if !ok {
						continue
					}

					entityInfo := map[string]interface{}{}

					if name, ok := entity["entity_name"].(string); ok {
						entityInfo["entity_name"] = name
					}
					if version, ok := entity["entity_version"].(string); ok {
						entityInfo["entity_version"] = version
					}
					if name, ok := entity["name"].(string); ok {
						entityInfo["served_entity_name"] = name
					}

					// Workload sizing
					if ws, ok := entity["workload_size"].(string); ok {
						entityInfo["workload_size"] = ws
					}
					if wt, ok := entity["workload_type"].(string); ok && wt != "" {
						entityInfo["workload_type"] = wt
					}

					// Throughput-based scaling
					if minThroughput, ok := entity["min_provisioned_throughput"].(float64); ok && minThroughput > 0 {
						entityInfo["min_provisioned_throughput"] = int(minThroughput)
					}
					if maxThroughput, ok := entity["max_provisioned_throughput"].(float64); ok && maxThroughput > 0 {
						entityInfo["max_provisioned_throughput"] = int(maxThroughput)
					}

					// Scale to zero
					if scaleToZero, ok := entity["scale_to_zero_enabled"].(bool); ok {
						entityInfo["scale_to_zero_enabled"] = scaleToZero
					}

					entities = append(entities, entityInfo)
				}
				if len(entities) > 0 {
					endpointInfo["served_entities"] = entities
				}
			}
		}

		return endpointInfo
	})

	// Collect non-nil results
	var filtered []map[string]interface{}
	for _, r := range results {
		if r != nil {
			filtered = append(filtered, r)
		}
	}

	util.Debug("Found %d serving endpoints for service principal", len(filtered))
	return filtered, nil
}

// permissionRank returns the numeric rank of a serving endpoint permission level
// Higher rank = more permissive
func permissionRank(permission string) int {
	switch permission {
	case "CAN_VIEW":
		return 1
	case "CAN_QUERY":
		return 2
	case "CAN_MANAGE":
		return 3
	default:
		return 0
	}
}

func checkCatalogAndSchemas(client *Client, catalogName, spName, spAppID string) []map[string]interface{} {
	var grants []map[string]interface{}

	// Check catalog permissions
	grantsPath := fmt.Sprintf("/api/2.1/unity-catalog/permissions/catalog/%s", url.QueryEscape(catalogName))
	grantsResp, err := client.Get(context.Background(), grantsPath)
	if err != nil {
		util.Debug("Failed to get grants for catalog %s: %v", catalogName, err)
	} else {
		var grantsResult map[string]interface{}
		if err := client.ParseJSONResponse(grantsResp, &grantsResult); err == nil {
			if privilegeAssignments, ok := grantsResult["privilege_assignments"].([]interface{}); ok {
				for _, assignment := range privilegeAssignments {
					a, ok := assignment.(map[string]interface{})
					if !ok {
						continue
					}

					principal, _ := a["principal"].(string)
					if principalMatches(principal, spName, spAppID) {
						grants = append(grants, map[string]interface{}{
							"securable_type": "CATALOG",
							"securable_name": catalogName,
							"privileges":     extractPrivileges(a["privileges"]),
						})
						break
					}
				}
			}
		}
	}

	// Check schemas in this catalog
	schemasPath := fmt.Sprintf("/api/2.1/unity-catalog/schemas?catalog_name=%s", url.QueryEscape(catalogName))
	schemasResp, err := client.Get(context.Background(), schemasPath)
	if err != nil {
		return grants
	}

	var schemasResult map[string]interface{}
	if err := client.ParseJSONResponse(schemasResp, &schemasResult); err != nil {
		return grants
	}

	schemas, ok := schemasResult["schemas"].([]interface{})
	if !ok {
		return grants
	}

	// Use ParallelExecutor for schema permission checks
	// Create executor with no concurrency limit
	executor := util.NewParallelExecutor[map[string]interface{}](0)

	// Filter valid schemas and prepare for executor
	var schemaItems []interface{}
	for _, schema := range schemas {
		s, ok := schema.(map[string]interface{})
		if !ok {
			continue
		}

		fullName, _ := s["full_name"].(string)
		if fullName != "" {
			schemaItems = append(schemaItems, fullName)
		}
	}

	results := executor.Execute(schemaItems, func(item interface{}) map[string]interface{} {
		schemaFullName := item.(string)

		schemaGrantsPath := fmt.Sprintf("/api/2.1/unity-catalog/permissions/schema/%s", url.QueryEscape(schemaFullName))
		schemaGrantsResp, err := client.Get(context.Background(), schemaGrantsPath)
		if err != nil {
			return nil
		}

		var schemaGrantsResult map[string]interface{}
		if err := client.ParseJSONResponse(schemaGrantsResp, &schemaGrantsResult); err != nil {
			return nil
		}

		schemaPrivileges, ok := schemaGrantsResult["privilege_assignments"].([]interface{})
		if !ok {
			return nil
		}

		for _, assignment := range schemaPrivileges {
			a, ok := assignment.(map[string]interface{})
			if !ok {
				continue
			}

			principal, _ := a["principal"].(string)
			if principalMatches(principal, spName, spAppID) {
				return map[string]interface{}{
					"securable_type": "SCHEMA",
					"securable_name": schemaFullName,
					"privileges":     extractPrivileges(a["privileges"]),
				}
			}
		}
		return nil
	})

	// Collect schema results
	for _, result := range results {
		if result != nil {
			grants = append(grants, result)
		}
	}

	return grants
}

// getOAuthTokens retrieves OAuth tokens for the service principal and checks for expiry warnings
func getOAuthTokens(client *Client, spID string) ([]map[string]interface{}, error) {
	// Get tokens using the SCIM API - service principal tokens endpoint
	path := fmt.Sprintf("/api/2.0/token-management/tokens?created_by_id=%s", spID)
	resp, err := client.Get(context.Background(), path)
	if err != nil {
		util.Debug("Failed to get OAuth tokens: %v", err)
		return nil, err
	}

	var result map[string]interface{}
	if err := client.ParseJSONResponse(resp, &result); err != nil {
		util.Debug("Failed to parse OAuth tokens response: %v", err)
		return nil, err
	}

	tokenInfos, ok := result["token_infos"].([]interface{})
	if !ok || len(tokenInfos) == 0 {
		util.Debug("No tokens found for service principal")
		return nil, nil
	}

	util.Debug("Found %d tokens for service principal", len(tokenInfos))

	var tokens []map[string]interface{}
	now := time.Now()
	warningThreshold := 14 * 24 * time.Hour // 14 days

	for _, t := range tokenInfos {
		token, ok := t.(map[string]interface{})
		if !ok {
			continue
		}

		tokenInfo := map[string]interface{}{}

		// Token ID
		if tokenID, ok := token["token_id"].(string); ok {
			tokenInfo["token_id"] = tokenID
		}

		// Comment/description
		if comment, ok := token["comment"].(string); ok {
			tokenInfo["comment"] = comment
		}

		// Created by
		if createdByUsername, ok := token["created_by_username"].(string); ok {
			tokenInfo["created_by"] = createdByUsername
		}

		// Creation time
		if creationTime, ok := token["creation_time"].(float64); ok {
			createdAt := time.Unix(int64(creationTime)/1000, 0)
			tokenInfo["created_at"] = createdAt.Format("2006-01-02 15:04:05")
		}

		// Expiry time - check for warnings
		if expiryTime, ok := token["expiry_time"].(float64); ok && expiryTime > 0 {
			expiresAt := time.Unix(int64(expiryTime)/1000, 0)
			tokenInfo["expires_at"] = expiresAt.Format("2006-01-02 15:04:05")

			timeUntilExpiry := expiresAt.Sub(now)
			if timeUntilExpiry <= 0 {
				tokenInfo["status"] = "EXPIRED"
				tokenInfo["status_message"] = "Token has expired"
			} else if timeUntilExpiry <= warningThreshold {
				daysLeft := int(timeUntilExpiry.Hours() / 24)
				tokenInfo["status"] = "EXPIRING_SOON"
				tokenInfo["status_message"] = fmt.Sprintf("Expires in %d days", daysLeft)
				tokenInfo["days_until_expiry"] = daysLeft
			} else {
				daysLeft := int(timeUntilExpiry.Hours() / 24)
				tokenInfo["status"] = "ACTIVE"
				tokenInfo["days_until_expiry"] = daysLeft
			}
		} else {
			tokenInfo["status"] = "NO_EXPIRY"
			tokenInfo["status_message"] = "Token has no expiry date"
		}

		tokens = append(tokens, tokenInfo)
	}

	return tokens, nil
}

// getRecentJobRuns retrieves recent job runs for jobs owned by or running as the service principal
// It returns the last 5 runs for each job with their status
func getRecentJobRuns(client *Client, spName, spAppID string) ([]map[string]interface{}, error) {
	// First get the jobs that belong to this SP
	jobs, err := getJobs(client, spName, spAppID)
	if err != nil || len(jobs) == 0 {
		util.Debug("No jobs found for service principal, skipping recent runs")
		return nil, nil
	}

	util.Debug("Fetching recent runs for %d jobs", len(jobs))

	// Use ParallelExecutor to fetch runs concurrently
	executor := util.NewParallelExecutor[map[string]interface{}](0)

	jobItems := make([]interface{}, len(jobs))
	for i, j := range jobs {
		jobItems[i] = j
	}

	results := executor.Execute(jobItems, func(item interface{}) map[string]interface{} {
		job, ok := item.(map[string]interface{})
		if !ok {
			return nil
		}

		jobID := job["job_id"]
		jobName, _ := job["name"].(string)

		// Convert job ID to string for API call
		var jobIDStr string
		switch v := jobID.(type) {
		case float64:
			jobIDStr = fmt.Sprintf("%.0f", v)
		case int, int64:
			jobIDStr = fmt.Sprintf("%d", v)
		default:
			jobIDStr = fmt.Sprintf("%v", v)
		}

		// Get last 5 runs for this job
		path := fmt.Sprintf("/api/2.1/jobs/runs/list?job_id=%s&limit=5", jobIDStr)
		resp, err := client.Get(context.Background(), path)
		if err != nil {
			util.Debug("Failed to get runs for job %s: %v", jobIDStr, err)
			return nil
		}

		var runsResult map[string]interface{}
		if err := client.ParseJSONResponse(resp, &runsResult); err != nil {
			return nil
		}

		runs, ok := runsResult["runs"].([]interface{})
		if !ok || len(runs) == 0 {
			return nil
		}

		var recentRuns []map[string]interface{}
		failureCount := 0
		successCount := 0

		for _, r := range runs {
			run, ok := r.(map[string]interface{})
			if !ok {
				continue
			}

			runInfo := map[string]interface{}{}

			// Run ID
			if runID, ok := run["run_id"].(float64); ok {
				runInfo["run_id"] = int64(runID)
			}

			// State
			if state, ok := run["state"].(map[string]interface{}); ok {
				if lifeCycleState, ok := state["life_cycle_state"].(string); ok {
					runInfo["life_cycle_state"] = lifeCycleState
				}
				if resultState, ok := state["result_state"].(string); ok {
					runInfo["result_state"] = resultState
					if resultState == "SUCCESS" {
						successCount++
					} else if resultState == "FAILED" || resultState == "TIMEDOUT" || resultState == "CANCELED" {
						failureCount++
					}
				}
				if stateMessage, ok := state["state_message"].(string); ok && stateMessage != "" {
					// Truncate long messages
					if len(stateMessage) > 100 {
						stateMessage = stateMessage[:100] + "..."
					}
					runInfo["state_message"] = stateMessage
				}
			}

			// Start time
			if startTime, ok := run["start_time"].(float64); ok && startTime > 0 {
				startedAt := time.Unix(int64(startTime)/1000, 0)
				runInfo["started_at"] = startedAt.Format("2006-01-02 15:04:05")
			}

			// End time
			if endTime, ok := run["end_time"].(float64); ok && endTime > 0 {
				endedAt := time.Unix(int64(endTime)/1000, 0)
				runInfo["ended_at"] = endedAt.Format("2006-01-02 15:04:05")
			}

			// Run duration
			if duration, ok := run["run_duration"].(float64); ok && duration > 0 {
				durationSec := int(duration / 1000)
				if durationSec >= 3600 {
					runInfo["duration"] = fmt.Sprintf("%dh %dm", durationSec/3600, (durationSec%3600)/60)
				} else if durationSec >= 60 {
					runInfo["duration"] = fmt.Sprintf("%dm %ds", durationSec/60, durationSec%60)
				} else {
					runInfo["duration"] = fmt.Sprintf("%ds", durationSec)
				}
			}

			recentRuns = append(recentRuns, runInfo)
		}

		// Return job info with runs
		return map[string]interface{}{
			"job_id":        jobID,
			"job_name":      jobName,
			"runs":          recentRuns,
			"success_count": successCount,
			"failure_count": failureCount,
			"total_runs":    len(recentRuns),
		}
	})

	// Collect non-nil results
	var jobRuns []map[string]interface{}
	for _, r := range results {
		if r != nil {
			jobRuns = append(jobRuns, r)
		}
	}

	util.Debug("Retrieved recent runs for %d jobs", len(jobRuns))
	return jobRuns, nil
}
