package databricks

import (
	"context"
	"fmt"
	"net/url"
	"strings"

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

	report := map[string]interface{}{
		"service_principal": sp,
		"workspace_host":    client.baseURL,
		"generated_at":      util.GetCurrentTimestamp(),
	}

	// Get jobs - pass both name and app ID since run_as can be either
	jobs, _ := getJobs(client, spName, spAppID)
	if jobs != nil {
		report["jobs"] = jobs
	}

	// Get clusters
	clusters, _ := getClusters(client, spName, spAppID)
	if clusters != nil {
		report["clusters"] = clusters
	}

	// Get secret scopes
	scopes, _ := getSecretScopes(client, spName)
	if scopes != nil {
		report["secret_scopes"] = scopes
	}

	// Get catalog grants (Unity Catalog permissions)
	grants, _ := getCatalogGrants(client, spName, spAppID)
	if grants != nil {
		report["catalog_grants"] = grants
	}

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

	var filtered []map[string]interface{}
	for _, scope := range scopes {
		s := scope.(map[string]interface{})
		scopeName := s["name"].(string)

		// Check ACLs
		aclPath := fmt.Sprintf("/api/2.0/secrets/acls/list?scope=%s", url.QueryEscape(scopeName))
		aclResp, err := client.Get(context.Background(), aclPath)
		if err != nil {
			continue
		}

		var aclResult map[string]interface{}
		if err := client.ParseJSONResponse(aclResp, &aclResult); err != nil {
			continue
		}

		items, ok := aclResult["items"].([]interface{})
		if !ok {
			continue
		}

		for _, item := range items {
			acl := item.(map[string]interface{})
			if acl["principal"].(string) == spName {
				filtered = append(filtered, map[string]interface{}{
					"scope_name":   scopeName,
					"backend_type": s["backend_type"],
					"permission":   acl["permission"],
				})
				break
			}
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
