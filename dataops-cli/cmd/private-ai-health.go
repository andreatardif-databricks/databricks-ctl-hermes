package cmd

import (
	"context"
	"fmt"
	"os"

	"github.com/spf13/cobra"

	"github.com/CrisisTextLine/dataops-cli/services/privateai"
	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// privateAIHealthCmd represents the health subcommand
var privateAIHealthCmd = &cobra.Command{
	Use:   "health",
	Short: "Generate comprehensive health report for a Private AI environment",
	Long: `Generate comprehensive health report for a Private AI environment.

This command performs a comprehensive health check of a Private AI deployment,
including:
  • ECS service status (desired vs running tasks)
  • Task health and recent failures
  • Load balancer and target group health
  • Network configuration (VPC, NAT Gateway, VPC Endpoints)
  • Container image status
  • DNS resolution and endpoint accessibility

The report provides actionable insights for troubleshooting and monitoring.

Examples:
  # Check health of ctl-dev environment
  dataops-cli private-ai health --environment ctl-dev

  # Check health with custom AWS profile
  dataops-cli private-ai health --environment ctl-prod --aws-profile my-profile

  # Get health report in JSON format
  dataops-cli private-ai health --environment ctl-dev --output json`,
	RunE: runPrivateAIHealth,
}

func init() {
	privateAICmd.AddCommand(privateAIHealthCmd)

	// Required flags
	privateAIHealthCmd.Flags().StringP("environment", "e", "", "Environment name (ctl-dev, ctl-prod, ctl-external-contractors)")
	privateAIHealthCmd.MarkFlagRequired("environment")
}

func runPrivateAIHealth(cmd *cobra.Command, args []string) error {
	ctx := context.Background()

	// Get flags
	environment, _ := cmd.Flags().GetString("environment")
	awsProfile, _ := cmd.Flags().GetString("aws-profile")
	outputFormat, _ := cmd.Flags().GetString("output")

	util.Debug("Running health check for environment: %s", environment)

	// Load configuration
	cfg := privateai.DefaultConfig()

	// Override AWS profile if specified
	if awsProfile != "" {
		env, err := cfg.GetEnvironment(environment)
		if err != nil {
			return err
		}
		env.AWSProfile = awsProfile
		util.Debug("Using custom AWS profile: %s", awsProfile)
	}

	// Generate health report
	util.Verbose("Generating health report for %s...", environment)
	report, err := privateai.GenerateHealthReport(ctx, environment, cfg)
	if err != nil {
		return util.CLIError(
			fmt.Sprintf("failed to generate health report for environment '%s'", environment),
			err,
		)
	}

	// Format and output report
	if outputFormat == "json" {
		output, err := privateai.FormatHealthReportJSON(report)
		if err != nil {
			return util.CLIError("failed to format health report as JSON", err)
		}
		fmt.Println(output)
	} else {
		output := privateai.FormatHealthReport(report)
		fmt.Print(output)
	}

	// Exit with error code if unhealthy
	if report.OverallStatus == "UNHEALTHY" {
		os.Exit(1)
	}

	return nil
}
