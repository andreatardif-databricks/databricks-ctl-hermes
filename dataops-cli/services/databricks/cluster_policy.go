package databricks

import (
	"context"
	"fmt"
	"net/url"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// GetClusterPolicyByName retrieves a cluster policy by name
func GetClusterPolicyByName(client *Client, policyName string) (map[string]interface{}, error) {
	// Fetch all cluster policies
	resp, err := client.Get(context.Background(), "/api/2.0/policies/clusters/list")
	if err != nil {
		return nil, util.DatabricksError("failed to list cluster policies", err)
	}

	var result map[string]interface{}
	if err := client.ParseJSONResponse(resp, &result); err != nil {
		return nil, util.DatabricksError("failed to parse cluster policies response", err)
	}

	policies, ok := result["policies"].([]interface{})
	if !ok || len(policies) == 0 {
		util.Debug("No cluster policies found in workspace")
		return nil, util.NotFoundError("cluster policy", policyName)
	}

	util.Debug("Found %d cluster policies in workspace", len(policies))

	// Find the policy with matching name
	for _, policy := range policies {
		p, ok := policy.(map[string]interface{})
		if !ok {
			continue
		}

		name, _ := p["name"].(string)
		if name == policyName {
			util.Debug("Found cluster policy: %s (ID: %s)", name, p["policy_id"])
			return p, nil
		}
	}

	return nil, util.NotFoundError("cluster policy", policyName)
}

// GetClustersByPolicyID retrieves all clusters created with a specific cluster policy
func GetClustersByPolicyID(client *Client, policyID string, includeTerminated bool) ([]map[string]interface{}, error) {
	// Build API path with policy_id filter
	path := fmt.Sprintf("/api/2.0/clusters/list?policy_id=%s", url.QueryEscape(policyID))

	resp, err := client.Get(context.Background(), path)
	if err != nil {
		return nil, util.DatabricksError("failed to list clusters", err)
	}

	var result map[string]interface{}
	if err := client.ParseJSONResponse(resp, &result); err != nil {
		return nil, util.DatabricksError("failed to parse clusters response", err)
	}

	clusters, ok := result["clusters"].([]interface{})
	if !ok || len(clusters) == 0 {
		util.Debug("No clusters found for policy ID: %s", policyID)
		return []map[string]interface{}{}, nil
	}

	util.Debug("Found %d total clusters for policy ID: %s", len(clusters), policyID)

	// Extract cluster details
	var clusterList []map[string]interface{}
	var filteredCount int
	var policyMismatchCount int

	for _, cluster := range clusters {
		c, ok := cluster.(map[string]interface{})
		if !ok {
			continue
		}

		// Verify the cluster actually has the requested policy ID
		// The API filter doesn't always work correctly, so we do client-side filtering
		clusterPolicyID, _ := c["policy_id"].(string)
		if clusterPolicyID != policyID {
			policyMismatchCount++
			util.Debug("Skipping cluster %s with policy ID %s (expected %s)", c["cluster_name"], clusterPolicyID, policyID)
			continue
		}

		state, _ := c["state"].(string)

		// Filter out terminated clusters unless explicitly requested
		// Note: Databricks cluster states include: PENDING, RUNNING, RESTARTING, RESIZING, TERMINATING, TERMINATED, ERROR, UNKNOWN
		if !includeTerminated && state == "TERMINATED" {
			filteredCount++
			util.Debug("Filtering out terminated cluster: %s (state: %s)", c["cluster_name"], state)
			continue
		}

		clusterInfo := map[string]interface{}{
			"cluster_id":   c["cluster_id"],
			"cluster_name": c["cluster_name"],
			"state":        state,
			"policy_id":    c["policy_id"],
		}

		// Extract timing information for cost calculation
		if startTime, ok := c["start_time"].(float64); ok {
			clusterInfo["start_time"] = startTime
		}
		if terminatedTime, ok := c["terminated_time"].(float64); ok {
			clusterInfo["terminated_time"] = terminatedTime
		}

		// Extract custom_tags if present
		if customTags, ok := c["custom_tags"].(map[string]interface{}); ok && len(customTags) > 0 {
			clusterInfo["custom_tags"] = customTags
		}

		// Include creator information if available
		if creator, ok := c["creator_user_name"].(string); ok {
			clusterInfo["creator"] = creator
		}

		clusterList = append(clusterList, clusterInfo)
	}

	if policyMismatchCount > 0 {
		util.Debug("Filtered out %d clusters with mismatched policy IDs", policyMismatchCount)
	}
	if filteredCount > 0 {
		util.Debug("Filtered out %d terminated clusters, returning %d active clusters", filteredCount, len(clusterList))
	}

	return clusterList, nil
}

// GetClusterPolicyReport generates a comprehensive report for clusters using a specific policy
func GetClusterPolicyReport(client *Client, policyName, policyID string, includeTerminated bool) (map[string]interface{}, error) {
	// Validate input - exactly one of policyName or policyID must be provided
	if policyName == "" && policyID == "" {
		return nil, util.ValidationError("either policy name or policy ID must be provided", nil)
	}
	if policyName != "" && policyID != "" {
		return nil, util.ValidationError("provide only one of policy name or policy ID", nil)
	}

	var policy map[string]interface{}
	var err error

	// If policy name is provided, resolve it to policy ID
	if policyName != "" {
		policy, err = GetClusterPolicyByName(client, policyName)
		if err != nil {
			return nil, err
		}
		policyID = policy["policy_id"].(string)
	} else {
		// If only policy ID is provided, fetch the policy details
		policyPath := fmt.Sprintf("/api/2.0/policies/clusters/get?policy_id=%s", url.QueryEscape(policyID))
		resp, err := client.Get(context.Background(), policyPath)
		if err != nil {
			return nil, util.DatabricksError("failed to get cluster policy", err)
		}

		if err := client.ParseJSONResponse(resp, &policy); err != nil {
			return nil, util.DatabricksError("failed to parse cluster policy response", err)
		}
	}

	// Fetch clusters using the policy ID
	clusters, err := GetClustersByPolicyID(client, policyID, includeTerminated)
	if err != nil {
		return nil, err
	}

	// Build the report
	report := map[string]interface{}{
		"cluster_policy": map[string]interface{}{
			"policy_id":   policy["policy_id"],
			"policy_name": policy["name"],
		},
		"clusters":           clusters,
		"workspace_host":     client.baseURL,
		"generated_at":       util.GetCurrentTimestamp(),
		"include_terminated": includeTerminated,
	}

	util.Debug("Generated cluster policy report with %d clusters", len(clusters))
	return report, nil
}
