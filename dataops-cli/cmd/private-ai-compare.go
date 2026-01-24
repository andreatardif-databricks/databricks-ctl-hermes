package cmd

import (
	"context"
	"fmt"
	"os"
	"os/exec"
	"strings"

	"github.com/spf13/cobra"

	"github.com/CrisisTextLine/dataops-cli/services/privateai"
	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// privateAICompareCmd represents the compare subcommand
var privateAICompareCmd = &cobra.Command{
	Use:   "compare",
	Short: "Compare configurations across multiple Private AI environments",
	Long: `Compare configurations across multiple Private AI environments.

This command generates a side-by-side comparison of configurations across
multiple environments, including:
  • ECS service configuration (desired count, status, launch type)
  • Task definition details (CPU, memory, revision, image)
  • Network configuration (VPC, subnets, security groups)
  • Container image versions and tags

This is useful for:
  • Detecting configuration drift between environments
  • Validating changes before promoting to production
  • Troubleshooting environment-specific issues
  • Audit and compliance checks

Examples:
  # Compare ctl-dev and ctl-prod
  dataops-cli private-ai compare --environments ctl-dev,ctl-prod

  # Compare all three environments
  dataops-cli private-ai compare --environments ctl-dev,ctl-prod,ctl-external-contractors

  # Get comparison in JSON format
  dataops-cli private-ai compare --environments ctl-dev,ctl-prod --output json`,
	RunE: runPrivateAICompare,
}

func init() {
	privateAICmd.AddCommand(privateAICompareCmd)

	// Required flags
	privateAICompareCmd.Flags().StringP("environments", "e", "", "Comma-separated list of environments to compare")
	privateAICompareCmd.MarkFlagRequired("environments")
}

func runPrivateAICompare(cmd *cobra.Command, args []string) error {
	ctx := context.Background()

	// Get flags
	environmentsStr, _ := cmd.Flags().GetString("environments")
	outputFormat, _ := cmd.Flags().GetString("output")
	isJSON := outputFormat == "json"

	util.Debug("Raw environments string: '%s'", environmentsStr)

	// Parse environments
	environments := strings.Split(environmentsStr, ",")
	validEnvironments := make([]string, 0, len(environments))
	for _, env := range environments {
		trimmed := strings.TrimSpace(env)
		if trimmed != "" {
			validEnvironments = append(validEnvironments, trimmed)
		}
	}
	environments = validEnvironments

	if len(environments) == 0 {
		return util.ValidationError(
			"no valid environments provided. Use --environments flag with comma-separated environment names (e.g., --environments ctl-dev,ctl-prod or \"ctl-dev, ctl-prod\" with quotes if using spaces)",
			nil,
		)
	}

	if len(environments) < 2 {
		// Check if the original string ends with a comma, which suggests the user added a space after the comma
		// and the shell split the arguments
		if strings.HasSuffix(strings.TrimSpace(environmentsStr), ",") {
			// Print the helpful tip directly in cyan
			tipMsg := "\n💡 Tip: It looks like you may have added a space after the comma. When using spaces, wrap the value in quotes:\n" +
				"   --environments \"ctl-dev, ctl-prod\" or use no spaces: --environments ctl-dev,ctl-prod\n"
			fmt.Fprint(os.Stderr, util.InfoColor.Sprint(tipMsg))

			// Return a simple error message
			return util.ValidationError(
				fmt.Sprintf("at least 2 environments are required for comparison. Found only: %v", environments),
				nil,
			)
		}
		return util.ValidationError("at least 2 environments are required for comparison", nil)
	}

	util.Debug("Comparing environments: %v", environments)

	// Load configuration
	cfg := privateai.DefaultConfig()

	// Validate all environments exist
	for _, env := range environments {
		if _, err := cfg.GetEnvironment(env); err != nil {
			return err
		}
	}

	// Check AWS authentication for all required profiles
	if err := checkAWSAuthentication(cfg, environments, isJSON); err != nil {
		return err
	}

	// Generate comparison report
	util.Verbose("Comparing %d environments...", len(environments))
	report, err := privateai.CompareEnvironments(ctx, environments, cfg)
	if err != nil {
		return util.CLIError("failed to generate comparison report", err)
	}

	// Format and output report
	if outputFormat == "json" {
		output, err := privateai.FormatComparisonReportJSON(report)
		if err != nil {
			return util.CLIError("failed to format comparison report as JSON", err)
		}
		fmt.Println(output)
	} else {
		output := privateai.FormatComparisonReport(report)
		fmt.Print(output)
	}

	return nil
}

// checkAWSAuthentication verifies AWS authentication for all required profiles
func checkAWSAuthentication(cfg *privateai.Config, environments []string, isJSON bool) error {
	// Collect unique AWS profiles needed for the selected environments
	profilesMap := make(map[string]bool)
	for _, envName := range environments {
		env, err := cfg.GetEnvironment(envName)
		if err != nil {
			return err
		}
		profilesMap[env.AWSProfile] = true
	}

	// Convert to slice
	profiles := make([]string, 0, len(profilesMap))
	for profile := range profilesMap {
		profiles = append(profiles, profile)
	}

	// Check authentication for each unique profile
	for _, profile := range profiles {
		if !isJSON {
			util.Step(0, fmt.Sprintf("Checking AWS authentication for profile: %s", profile))
		}
		util.Debug("Checking AWS authentication for profile: %s", profile)

		checkCmd := exec.Command("aws", "sts", "get-caller-identity", "--profile", profile)
		err := checkCmd.Run()
		if err != nil {
			// Not authenticated, need to login
			if !isJSON {
				util.Info("Not authenticated, running AWS SSO login")
			}
			util.Debug("Running aws sso login for profile: %s", profile)

			loginCmd := exec.Command("aws", "sso", "login", "--profile", profile)
			loginCmd.Stdout = os.Stdout
			loginCmd.Stderr = os.Stderr
			err = loginCmd.Run()
			if err != nil {
				if !isJSON {
					util.Error("Failed to authenticate with AWS SSO: %v", err)
				}
				return err
			}
			if !isJSON {
				util.Success("Authenticated with AWS SSO")
			}
		} else {
			if !isJSON {
				util.Success("Already authenticated with AWS")
			}
		}
	}

	if !isJSON && len(profiles) > 0 {
		util.Separator()
	}

	return nil
}
