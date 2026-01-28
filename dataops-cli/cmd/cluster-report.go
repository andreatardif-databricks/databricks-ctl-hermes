package cmd

import (
	"context"
	"fmt"
	"sort"

	"github.com/spf13/cobra"

	awsutil "github.com/CrisisTextLine/dataops-cli/services/aws"
	"github.com/CrisisTextLine/dataops-cli/services/databricks"
	"github.com/CrisisTextLine/dataops-cli/services/util"
)

var (
	clusterPolicyName        string
	clusterPolicyID          string
	clusterProfile           string
	clusterAWSProfile        string
	clusterIncludeTerminated bool
)

var clusterCmd = &cobra.Command{
	Use:   "cluster",
	Short: "Cluster operations",
	Long: `Cluster operations including generating reports for clusters.

Future support will include AWS cluster reporting via --aws-profile.`,
}

var clusterReportCmd = &cobra.Command{
	Use:   "report",
	Short: "Generate cluster report",
	Long: `Generate a report showing all clusters created with a specific cluster policy.

The report displays cluster details including names, states, IDs, and custom tags.
By default, only active clusters (non-terminated) are shown. Use --include-terminated to show all clusters.

Optionally, provide --aws-profile to fetch and display EC2 costs for each cluster from AWS Cost Explorer.

Examples:
  # By policy name (active clusters only)
  dataops-cli databricks cluster report --policy-name "my-policy" --profile ctl-dev

  # Include terminated clusters
  dataops-cli databricks cluster report --policy-name "my-policy" --profile ctl-dev --include-terminated

  # Include AWS costs
  dataops-cli databricks cluster report --policy-name "my-policy" --profile ctl-dev --aws-profile my-aws-profile --include-terminated

  # By policy ID
  dataops-cli databricks cluster report --policy-id "ABC123DEF456" --profile ctl-dev

  # JSON output
  dataops-cli databricks cluster report --policy-name "my-policy" --profile ctl-dev --output json`,
	RunE: func(cmd *cobra.Command, args []string) error {
		// Validate policy identifier
		if clusterPolicyName == "" && clusterPolicyID == "" {
			return util.ValidationError("provide either --policy-name or --policy-id", nil)
		}
		if clusterPolicyName != "" && clusterPolicyID != "" {
			return util.ValidationError("provide only one identifier", nil)
		}

		// Validate profile
		if clusterProfile == "" {
			return util.ValidationError("--profile is required", nil)
		}

		// Get Databricks profile
		dbProfile, err := databricks.GetProfile(clusterProfile)
		if err != nil {
			return err
		}

		// Create Databricks client
		client, err := databricks.NewClient(dbProfile.Host, clusterProfile)
		if err != nil {
			return err
		}

		// Generate report
		report, err := databricks.GetClusterPolicyReport(client, clusterPolicyName, clusterPolicyID, clusterIncludeTerminated)
		if err != nil {
			return err
		}

		// Fetch AWS costs if AWS profile is provided
		if clusterAWSProfile != "" {
			clusters, ok := report["clusters"].([]map[string]interface{})
			if ok && len(clusters) > 0 {
				util.Debug("Fetching AWS costs for %d clusters using profile %s", len(clusters), clusterAWSProfile)

				// Load AWS config
				awsCfg, err := awsutil.LoadAWSConfig(clusterAWSProfile)
				if err != nil {
					util.PrintWarning("Failed to load AWS config: %v. Skipping cost data.", err)
				} else {
					// Fetch costs concurrently
					costs := awsutil.GetClustersCosts(context.Background(), awsCfg, clusters)

					// Add costs to cluster data
					for i := range clusters {
						clusterID, _ := clusters[i]["cluster_id"].(string)
						if cost, ok := costs[clusterID]; ok {
							clusters[i]["cost_usd"] = cost
						}
					}
				}
			}
		}

		// Output based on format
		if util.GetOutputFormat() == "json" {
			return util.PrintJSON(report)
		}

		// Print text report
		printClusterReport(report)
		return nil
	},
}

func printClusterReport(report map[string]interface{}) {
	policy := report["cluster_policy"].(map[string]interface{})

	util.SectionHeader("Cluster Policy")
	fmt.Printf("  Policy ID:       %v\n", policy["policy_id"])
	fmt.Printf("  Policy Name:     %v\n", policy["policy_name"])
	fmt.Printf("  Workspace:       %v\n", report["workspace_host"])
	fmt.Println()

	// Clusters
	clusters, ok := report["clusters"].([]map[string]interface{})
	if !ok || len(clusters) == 0 {
		util.SectionHeader("Clusters (0)")
		fmt.Println("  No clusters found using this policy")
		fmt.Println()
		return
	}

	util.SectionHeader(fmt.Sprintf("Clusters (%d)", len(clusters)))
	for _, cluster := range clusters {
		clusterName, _ := cluster["cluster_name"].(string)
		state, _ := cluster["state"].(string)
		clusterID, _ := cluster["cluster_id"].(string)

		fmt.Printf("  • %s (%s)\n", clusterName, state)
		fmt.Printf("    ID:   %s\n", clusterID)

		// Display cost if available
		if cost, ok := cluster["cost_usd"].(float64); ok {
			if cost >= 0 {
				fmt.Printf("    Cost: $%.2f (EC2)\n", cost)
			} else {
				fmt.Printf("    Cost: N/A (data unavailable)\n")
			}
		}

		// Display creator if available
		if creator, ok := cluster["creator"].(string); ok && creator != "" {
			fmt.Printf("    Creator: %s\n", creator)
		}

		// Display custom tags if present
		if customTags, ok := cluster["custom_tags"].(map[string]interface{}); ok && len(customTags) > 0 {
			fmt.Println("    Tags:")

			// Sort tag keys for consistent output
			keys := make([]string, 0, len(customTags))
			for k := range customTags {
				keys = append(keys, k)
			}
			sort.Strings(keys)

			for _, key := range keys {
				value := customTags[key]
				fmt.Printf("      • %s: %v\n", key, value)
			}
		} else {
			fmt.Println("    Tags: (none)")
		}

		fmt.Println()
	}
}

func init() {
	clusterCmd.AddCommand(clusterReportCmd)
	databricksCmd.AddCommand(clusterCmd)

	clusterReportCmd.Flags().StringVar(&clusterPolicyName, "policy-name", "", "Cluster policy name")
	clusterReportCmd.Flags().StringVar(&clusterPolicyID, "policy-id", "", "Cluster policy ID")
	clusterReportCmd.Flags().StringVarP(&clusterProfile, "profile", "p", "", "Databricks profile (required)")
	clusterReportCmd.Flags().StringVar(&clusterAWSProfile, "aws-profile", "", "AWS profile for cost data (optional)")
	clusterReportCmd.Flags().BoolVar(&clusterIncludeTerminated, "include-terminated", false, "Include terminated clusters in the report")
	clusterReportCmd.MarkFlagRequired("profile")
}
