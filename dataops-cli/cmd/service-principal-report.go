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
	Long: `Generate a report for a service principal showing jobs, clusters, and secret scopes.

Examples:
  # By application ID
  dataops-cli databricks service-principal report --application-id <uuid> --profile ctl-dev

  # By display name
  dataops-cli databricks service-principal report --display-name "my-sp" --profile ctl-dev

  # JSON output
  dataops-cli databricks service-principal report --display-name "my-sp" --profile ctl-dev --output json`,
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
}

func init() {
	servicePrincipalCmd.AddCommand(servicePrincipalReportCmd)
	databricksCmd.AddCommand(servicePrincipalCmd)

	servicePrincipalReportCmd.Flags().StringVar(&spApplicationID, "application-id", "", "Application ID (UUID)")
	servicePrincipalReportCmd.Flags().StringVar(&spDisplayName, "display-name", "", "Display name")
	servicePrincipalReportCmd.Flags().StringVarP(&spProfile, "profile", "p", "", "Databricks profile (required)")
	servicePrincipalReportCmd.MarkFlagRequired("profile")
}
