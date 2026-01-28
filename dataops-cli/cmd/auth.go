package cmd

import (
	"fmt"
	"os"
	"os/exec"

	"github.com/spf13/cobra"

	"github.com/CrisisTextLine/dataops-cli/services/util"
)

var (
	loginProfile string
)

var loginCmd = &cobra.Command{
	Use:   "login",
	Short: "Authenticate with a Databricks workspace",
	Long: `Authenticate with a Databricks workspace using the Databricks CLI.

This command is a convenient wrapper around 'databricks auth login' that:
  • Checks if the Databricks CLI is installed
  • Runs the authentication flow for the specified profile
  • Opens your browser for OAuth authentication
  • Stores credentials in ~/.databrickscfg

The profile must already exist in your ~/.databrickscfg file with the workspace host configured.

Examples:
  # Authenticate with a specific profile
  dataops-cli databricks login --profile ctl-dev

  # Authenticate with ctl-datascience profile
  dataops-cli databricks login --profile ctl-datascience`,
	RunE: func(cmd *cobra.Command, args []string) error {
		// Validate profile is provided
		if loginProfile == "" {
			return util.ValidationError("--profile is required", nil)
		}

		// Check if databricks CLI is installed
		_, err := exec.LookPath("databricks")
		if err != nil {
			util.PrintError("Databricks CLI not found")
			fmt.Println()
			fmt.Println("Please install the Databricks CLI first:")
			fmt.Println("  • macOS: brew install databricks")
			fmt.Println("  • Other: https://docs.databricks.com/en/dev-tools/cli/install.html")
			return util.ValidationError("databricks CLI not installed", err)
		}

		util.PrintInfo(util.EmojiKey, "Authenticating with Databricks profile: %s", loginProfile)
		fmt.Println()

		// Run databricks auth login
		databricksCmd := exec.Command("databricks", "auth", "login", "--profile", loginProfile)
		databricksCmd.Stdout = os.Stdout
		databricksCmd.Stderr = os.Stderr
		databricksCmd.Stdin = os.Stdin

		if err := databricksCmd.Run(); err != nil {
			util.PrintError("Authentication failed")
			return util.AuthError("failed to authenticate with Databricks", err)
		}

		fmt.Println()
		util.PrintSuccess("Successfully authenticated with profile: %s", loginProfile)
		fmt.Println()
		fmt.Println("You can now use this profile with dataops-cli commands:")
		fmt.Printf("  dataops-cli databricks cluster report --policy-name \"<policy>\" --profile %s\n", loginProfile)
		fmt.Printf("  dataops-cli databricks service-principal report --display-name \"<sp>\" --profile %s\n", loginProfile)

		return nil
	},
}

func init() {
	databricksCmd.AddCommand(loginCmd)

	loginCmd.Flags().StringVarP(&loginProfile, "profile", "p", "", "Databricks profile name (required)")
	loginCmd.MarkFlagRequired("profile")
}
