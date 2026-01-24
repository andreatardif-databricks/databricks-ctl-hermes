package cmd

import (
	"github.com/spf13/cobra"
)

// privateAICmd represents the private-ai command
var privateAICmd = &cobra.Command{
	Use:   "private-ai",
	Short: "Private AI deployment health monitoring and diagnostics",
	Long: `Private AI deployment health monitoring and diagnostics.

This command provides comprehensive health checks and diagnostics for Private AI
ECS deployments across different environments (ctl-dev, ctl-prod, ctl-external-contractors).

Available subcommands:
  health   - Generate comprehensive health report for an environment
  compare  - Compare configurations across multiple environments

Examples:
  # Check health of ctl-dev environment
  dataops-cli private-ai health --environment ctl-dev

  # Compare ctl-dev and ctl-prod
  dataops-cli private-ai compare --environments ctl-dev,ctl-prod

  # Get health report in JSON format
  dataops-cli private-ai health --environment ctl-prod --output json`,
}

func init() {
	// Add private-ai command to root
	rootCmd.AddCommand(privateAICmd)

	// Global flags for private-ai subcommands
	privateAICmd.PersistentFlags().StringP("aws-profile", "p", "", "AWS profile to use (overrides environment default)")
	privateAICmd.PersistentFlags().StringP("region", "r", "us-east-1", "AWS region")
}
