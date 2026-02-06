package cmd

import (
	"fmt"
	"strings"

	"github.com/spf13/cobra"

	"github.com/CrisisTextLine/dataops-cli/services/databricks"
	"github.com/CrisisTextLine/dataops-cli/services/util"
)

var (
	spApplicationID string
	spDisplayName   string
	spProfile       string
)

var servicePrincipalCmd = &cobra.Command{
	Use:   "service-principal",
	Short: "Service principal operations",
}

var servicePrincipalReportCmd = &cobra.Command{
	Use:   "report",
	Short: "Generate service principal report",
	Long: `Generate a comprehensive audit report for a service principal showing jobs, clusters,
secret scopes, serving endpoint permissions, Unity Catalog grants, OAuth tokens, and recent job runs.

The report includes:
  - Service principal identity (ID, Application ID, groups, entitlements)
  - Jobs created by or running as the service principal
  - Clusters owned or assigned to the service principal
  - Secret scopes the service principal has access to
  - Serving endpoints with permission levels (CAN_VIEW, CAN_QUERY, CAN_MANAGE)
    and served model details (workload type, throughput, scale-to-zero)
  - Unity Catalog grants on catalogs and schemas
  - OAuth tokens with expiry warnings (expired, expiring within 14 days)
  - Recent job runs (last 5 per job) with success/failure counts

Examples:
  # By application ID
  dataops-cli databricks service-principal report --application-id <uuid> --profile ctl-dev

  # By display name
  dataops-cli databricks service-principal report --display-name "my-sp" --profile ctl-dev

  # JSON output for programmatic use
  dataops-cli databricks service-principal report --display-name "my-sp" --profile ctl-dev --output json

  # Pipe to jq to extract just recent job runs
  dataops-cli databricks service-principal report --display-name "my-sp" --profile ctl-prod --output json | jq '.recent_job_runs'`,
	RunE: func(cmd *cobra.Command, args []string) error {
		// Validate flags
		if spApplicationID == "" && spDisplayName == "" {
			return util.ValidationError("provide either --application-id or --display-name", nil)
		}
		if spApplicationID != "" && spDisplayName != "" {
			return util.ValidationError("provide only one identifier", nil)
		}
		if spProfile == "" {
			return util.ValidationError("--profile is required", nil)
		}

		// Get profile
		dbProfile, err := databricks.GetProfile(spProfile)
		if err != nil {
			return err
		}

		// Create client
		client, err := databricks.NewClient(dbProfile.Host, spProfile)
		if err != nil {
			return err
		}

		// Generate report
		report, err := databricks.GetServicePrincipalReport(client, spApplicationID, spDisplayName)
		if err != nil {
			return err
		}

		// Output based on format
		if util.GetOutputFormat() == "json" {
			return util.PrintJSON(report)
		}

		// Print text report
		printServicePrincipalReport(report)
		return nil
	},
}

func printServicePrincipalReport(report map[string]interface{}) {
	sp := report["service_principal"].(map[string]interface{})

	util.SectionHeader("Service Principal")
	fmt.Printf("  ID:              %v\n", sp["id"])
	fmt.Printf("  Application ID:  %v\n", sp["applicationId"])
	fmt.Printf("  Display Name:    %v\n", sp["displayName"])
	fmt.Printf("  Active:          %v\n", sp["active"])
	fmt.Printf("  Workspace:       %v\n", report["workspace_host"])

	// Show groups if available
	if groups, ok := sp["groups"].([]interface{}); ok && len(groups) > 0 {
		fmt.Println()
		fmt.Println("  Groups:")
		for _, g := range groups {
			group := g.(map[string]interface{})
			fmt.Printf("    • %v\n", group["display"])
		}
	}

	// Show entitlements if available
	if entitlements, ok := sp["entitlements"].([]interface{}); ok && len(entitlements) > 0 {
		fmt.Println()
		fmt.Println("  Entitlements:")
		for _, e := range entitlements {
			ent := e.(map[string]interface{})
			fmt.Printf("    • %v\n", ent["value"])
		}
	}

	fmt.Println()

	// Jobs
	if jobs, ok := report["jobs"].([]map[string]interface{}); ok && len(jobs) > 0 {
		util.SectionHeader(fmt.Sprintf("Jobs (%d)", len(jobs)))
		for _, job := range jobs {
			fmt.Printf("  • %v\n", job["name"])

			// Show cluster information if available
			if clusterInfo, ok := job["cluster_info"].([]map[string]interface{}); ok && len(clusterInfo) > 0 {
				for _, cluster := range clusterInfo {
					task, _ := cluster["task"].(string)
					clusterType, _ := cluster["type"].(string)

					if task != "default" {
						fmt.Printf("    Task: %s\n", task)
					}

					switch clusterType {
					case "new_cluster":
						fmt.Printf("    Cluster: New cluster (ephemeral)\n")
						if singleUser, ok := cluster["single_user_name"].(string); ok {
							fmt.Printf("      Single User: %s\n", singleUser)
						}
						if runAs, ok := cluster["run_as_user_name"].(string); ok {
							fmt.Printf("      Run As: %s\n", runAs)
						}
					case "existing_cluster":
						clusterID, _ := cluster["cluster_id"].(string)
						fmt.Printf("    Cluster: Existing cluster (%s)\n", clusterID)
					case "job_cluster":
						jobClusterKey, _ := cluster["job_cluster_key"].(string)
						fmt.Printf("    Cluster: Job cluster (%s)\n", jobClusterKey)
					}
				}
			}
		}
		fmt.Println()
	}

	// Clusters
	if clusters, ok := report["clusters"].([]map[string]interface{}); ok && len(clusters) > 0 {
		util.SectionHeader(fmt.Sprintf("Clusters (%d)", len(clusters)))
		for _, cluster := range clusters {
			fmt.Printf("  • %v (%v)\n", cluster["cluster_name"], cluster["state"])
			fmt.Printf("    ID:     %v\n", cluster["cluster_id"])
			if runAs, ok := cluster["run_as"].(string); ok && runAs != "" {
				fmt.Printf("    Run As: %v\n", runAs)
			}
		}
		fmt.Println()
	}

	// Secret Scopes
	if scopes, ok := report["secret_scopes"].([]map[string]interface{}); ok && len(scopes) > 0 {
		util.SectionHeader(fmt.Sprintf("Secret Scopes (%d)", len(scopes)))
		for _, scope := range scopes {
			fmt.Printf("  • %v (%v)\n", scope["scope_name"], scope["permission"])
		}
		fmt.Println()
	}

	// Serving Endpoints
	if endpoints, ok := report["serving_endpoints"].([]map[string]interface{}); ok && len(endpoints) > 0 {
		util.SectionHeader(fmt.Sprintf("Serving Endpoints (%d)", len(endpoints)))
		for _, ep := range endpoints {
			endpointName, _ := ep["endpoint_name"].(string)
			state, _ := ep["state"].(string)

			// Build the permission/role label
			var roleLabel string
			isCreator, _ := ep["is_creator"].(bool)
			permission, _ := ep["permission"].(string)
			if isCreator && permission != "" {
				roleLabel = fmt.Sprintf("creator, %s", permission)
			} else if isCreator {
				roleLabel = "creator"
			} else if permission != "" {
				roleLabel = permission
			}

			if state != "" {
				fmt.Printf("  • %s [%s] (%s)\n", endpointName, state, roleLabel)
			} else {
				fmt.Printf("  • %s (%s)\n", endpointName, roleLabel)
			}

			// Show config update state if present (e.g., IN_PROGRESS, PENDING)
			if configUpdate, ok := ep["config_update"].(string); ok && configUpdate != "" && configUpdate != "NOT_UPDATING" {
				fmt.Printf("    Config Update: %s\n", configUpdate)
			}

			// Show served models
			if models, ok := ep["served_models"].([]map[string]interface{}); ok && len(models) > 0 {
				fmt.Println("    Served Models:")
				for _, model := range models {
					modelName, _ := model["model_name"].(string)
					modelVersion, _ := model["model_version"].(string)
					servedModelName, _ := model["served_model_name"].(string)

					label := modelName
					if modelVersion != "" {
						label = fmt.Sprintf("%s (v%s)", modelName, modelVersion)
					}
					if servedModelName != "" && servedModelName != modelName {
						label = fmt.Sprintf("%s → %s", servedModelName, label)
					}
					fmt.Printf("      - %s\n", label)

					// Show sizing info
					printServingModelScaling(model)
				}
			}

			// Show served entities (newer API format)
			if entities, ok := ep["served_entities"].([]map[string]interface{}); ok && len(entities) > 0 {
				fmt.Println("    Served Entities:")
				for _, entity := range entities {
					entityName, _ := entity["entity_name"].(string)
					entityVersion, _ := entity["entity_version"].(string)
					servedEntityName, _ := entity["served_entity_name"].(string)

					label := entityName
					if entityVersion != "" {
						label = fmt.Sprintf("%s (v%s)", entityName, entityVersion)
					}
					if servedEntityName != "" && servedEntityName != entityName {
						label = fmt.Sprintf("%s → %s", servedEntityName, label)
					}
					fmt.Printf("      - %s\n", label)

					// Show sizing info
					printServingModelScaling(entity)
				}
			}
		}
		fmt.Println()
	}

	// Catalog Grants (Unity Catalog permissions)
	if grants, ok := report["catalog_grants"].([]map[string]interface{}); ok && len(grants) > 0 {
		// Separate catalogs and schemas
		var catalogs []map[string]interface{}
		var schemas []map[string]interface{}

		for _, grant := range grants {
			securableType, _ := grant["securable_type"].(string)
			if securableType == "CATALOG" {
				catalogs = append(catalogs, grant)
			} else if securableType == "SCHEMA" {
				schemas = append(schemas, grant)
			}
		}

		// Display catalogs
		if len(catalogs) > 0 {
			util.SectionHeader(fmt.Sprintf("Catalogs (%d)", len(catalogs)))
			for _, grant := range catalogs {
				securableName, _ := grant["securable_name"].(string)
				fmt.Printf("  • %s\n", securableName)

				if privs, ok := grant["privileges"].([]string); ok && len(privs) > 0 {
					fmt.Printf("    Privileges: %s\n", strings.Join(privs, ", "))
				}
			}
			fmt.Println()
		}

		// Display schemas
		if len(schemas) > 0 {
			util.SectionHeader(fmt.Sprintf("Schemas (%d)", len(schemas)))
			for _, grant := range schemas {
				securableName, _ := grant["securable_name"].(string)
				fmt.Printf("  • %s\n", securableName)

				if privs, ok := grant["privileges"].([]string); ok && len(privs) > 0 {
					fmt.Printf("    Privileges: %s\n", strings.Join(privs, ", "))
				}
			}
			fmt.Println()
		}
	}

	// OAuth Tokens (with expiry warnings)
	if tokens, ok := report["oauth_tokens"].([]map[string]interface{}); ok && len(tokens) > 0 {
		// Count tokens by status
		expiredCount := 0
		expiringCount := 0
		activeCount := 0
		for _, token := range tokens {
			status, _ := token["status"].(string)
			switch status {
			case "EXPIRED":
				expiredCount++
			case "EXPIRING_SOON":
				expiringCount++
			case "ACTIVE", "NO_EXPIRY":
				activeCount++
			}
		}

		header := fmt.Sprintf("OAuth Tokens (%d)", len(tokens))
		if expiredCount > 0 || expiringCount > 0 {
			header = fmt.Sprintf("OAuth Tokens (%d) ⚠️", len(tokens))
		}
		util.SectionHeader(header)

		if expiredCount > 0 {
			util.PrintWarning("%d token(s) EXPIRED", expiredCount)
		}
		if expiringCount > 0 {
			util.PrintWarning("%d token(s) expiring within 14 days", expiringCount)
		}

		for _, token := range tokens {
			tokenID, _ := token["token_id"].(string)
			status, _ := token["status"].(string)
			comment, _ := token["comment"].(string)

			// Display token with status indicator
			statusIcon := "✓"
			if status == "EXPIRED" {
				statusIcon = "✗"
			} else if status == "EXPIRING_SOON" {
				statusIcon = "⚠"
			}

			label := tokenID
			if comment != "" {
				label = comment
				if len(label) > 40 {
					label = label[:40] + "..."
				}
			}

			fmt.Printf("  %s %s\n", statusIcon, label)

			if status == "EXPIRED" {
				fmt.Printf("      Status: EXPIRED\n")
			} else if status == "EXPIRING_SOON" {
				if days, ok := token["days_until_expiry"].(int); ok {
					fmt.Printf("      Status: Expires in %d days\n", days)
				}
			} else if status == "ACTIVE" {
				if days, ok := token["days_until_expiry"].(int); ok {
					fmt.Printf("      Status: Active (%d days remaining)\n", days)
				}
			} else if status == "NO_EXPIRY" {
				fmt.Printf("      Status: No expiry date\n")
			}

			if expiresAt, ok := token["expires_at"].(string); ok {
				fmt.Printf("      Expires: %s\n", expiresAt)
			}
		}
		fmt.Println()
	}

	// Recent Job Runs (with failure analysis)
	if jobRuns, ok := report["recent_job_runs"].([]map[string]interface{}); ok && len(jobRuns) > 0 {
		// Calculate total failures across all jobs
		totalFailures := 0
		totalRuns := 0
		for _, job := range jobRuns {
			if fc, ok := job["failure_count"].(int); ok {
				totalFailures += fc
			}
			if tr, ok := job["total_runs"].(int); ok {
				totalRuns += tr
			}
		}

		header := fmt.Sprintf("Recent Job Runs (%d jobs)", len(jobRuns))
		if totalFailures > 0 {
			header = fmt.Sprintf("Recent Job Runs (%d jobs, %d failures) ⚠️", len(jobRuns), totalFailures)
		}
		util.SectionHeader(header)

		for _, job := range jobRuns {
			jobName, _ := job["job_name"].(string)
			successCount, _ := job["success_count"].(int)
			failureCount, _ := job["failure_count"].(int)
			runs, _ := job["runs"].([]map[string]interface{})

			// Show job name with success/failure counts
			if failureCount > 0 {
				fmt.Printf("  • %s (%d✓ / %d✗)\n", jobName, successCount, failureCount)
			} else if successCount > 0 {
				fmt.Printf("  • %s (%d✓)\n", jobName, successCount)
			} else {
				fmt.Printf("  • %s\n", jobName)
			}

			// Show last 5 runs
			if len(runs) > 0 {
				fmt.Println("    Recent runs:")
				for _, run := range runs {
					resultState, _ := run["result_state"].(string)
					startedAt, _ := run["started_at"].(string)
					duration, _ := run["duration"].(string)

					// Status icon
					icon := "○"
					switch resultState {
					case "SUCCESS":
						icon = "✓"
					case "FAILED", "TIMEDOUT":
						icon = "✗"
					case "CANCELED":
						icon = "⊘"
					}

					// Format the run info
					runInfo := fmt.Sprintf("      %s %s", icon, resultState)
					if startedAt != "" {
						runInfo += fmt.Sprintf(" | %s", startedAt)
					}
					if duration != "" {
						runInfo += fmt.Sprintf(" | %s", duration)
					}
					fmt.Println(runInfo)

					// Show error message for failures
					if resultState == "FAILED" || resultState == "TIMEDOUT" {
						if msg, ok := run["state_message"].(string); ok && msg != "" {
							fmt.Printf("        Error: %s\n", msg)
						}
					}
				}
			}
		}
		fmt.Println()
	}
}

// printServingModelScaling prints the scaling/workload details for a served model or entity
func printServingModelScaling(model map[string]interface{}) {
	workloadSize, hasSize := model["workload_size"].(string)
	workloadType, hasType := model["workload_type"].(string)
	minThroughput, hasMin := model["min_provisioned_throughput"]
	maxThroughput, hasMax := model["max_provisioned_throughput"]
	scaleToZero, hasScale := model["scale_to_zero_enabled"].(bool)

	if hasSize {
		if hasType && workloadType != "" {
			fmt.Printf("        Workload: %s (%s)\n", workloadSize, workloadType)
		} else {
			fmt.Printf("        Workload: %s\n", workloadSize)
		}
	}

	if hasMin && hasMax {
		fmt.Printf("        Throughput: %v – %v tokens/sec\n", minThroughput, maxThroughput)
	}

	if hasScale {
		if scaleToZero {
			fmt.Println("        Scale to Zero: enabled")
		} else {
			fmt.Println("        Scale to Zero: disabled")
		}
	}
}

func init() {
	servicePrincipalCmd.AddCommand(servicePrincipalReportCmd)
	databricksCmd.AddCommand(servicePrincipalCmd)

	servicePrincipalReportCmd.Flags().StringVar(&spApplicationID, "application-id", "", "Application ID (UUID)")
	servicePrincipalReportCmd.Flags().StringVar(&spDisplayName, "display-name", "", "Display name")
	servicePrincipalReportCmd.Flags().StringVarP(&spProfile, "profile", "p", "", "Databricks profile (required)")
	servicePrincipalReportCmd.MarkFlagRequired("profile")
}
