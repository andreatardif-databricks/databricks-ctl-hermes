package cmd

import (
	"fmt"
	"os"

	"github.com/CrisisTextLine/dataops-cli/services/util"
	"github.com/spf13/cobra"
)

// Version information - set during build time
var (
	// Version is the semantic version of the CLI
	Version = "dev"
	// Commit is the git commit hash
	Commit = "none"
	// BuildDate is when the binary was built
	BuildDate = "unknown"
)

// rootCmd represents the base command when called without any subcommands.
// Example: `dataops-cli --version`
//
// In Go, we use struct literals to create new instances.
// The &cobra.Command{...} creates a pointer to a Command struct.
// Fields are set using `FieldName: value` syntax.
var rootCmd = &cobra.Command{
	Use:   "dataops-cli",
	Short: "A CLI toolbox for DataOps tasks including Databricks and Private AI monitoring",
	Long: `dataops-cli is a CLI tool for DataOps tasks including:
  • Databricks workspace token validation
  • Databricks service principal reporting
  • Databricks cluster reporting by policy
  • Private AI deployment health monitoring and diagnostics

Key features:
  • Authenticate with Databricks workspaces
  • Validate tokens stored in AWS Secrets Manager against Databricks API
  • Generate comprehensive reports for Databricks service principals
  • List clusters by policy with custom tags
  • Monitor Private AI ECS deployments across environments
  • Compare configurations across multiple environments

Configuration:
  • Databricks profiles from ~/.databrickscfg
  • AWS profiles from ~/.aws/config

Examples:
  # Authenticate with Databricks
  dataops-cli databricks login --profile ctl-dev

  # Generate cluster report by policy
  dataops-cli databricks cluster report --policy-name "Personal Compute" --profile ctl-dev

  # Generate service principal report
  dataops-cli databricks service-principal report --display-name my-sp --profile ctl-dev

  # Validate a workspace token
  dataops-cli workspace-token validate --secret-name my-secret --aws-profile my-aws-profile

  # Check Private AI health
  dataops-cli private-ai health --environment ctl-dev

  # Compare Private AI environments
  dataops-cli private-ai compare --environments ctl-dev,ctl-prod

  # Get help
  dataops-cli --help`,
	// Version is a special field that automatically handles --version flag
	Version: Version,
}

// Execute is called by main.go. It runs the root command.
//
// Go Concept: Error Handling Pattern
// In Go, functions return errors as the last return value.
// The calling code checks if err != nil and handles it.
// This is explicit and forces you to think about error cases.
func Execute() {
	// rootCmd.Execute() returns an error if anything goes wrong
	// Cobra will handle printing the error, so we just need to exit with the right code
	if err := rootCmd.Execute(); err != nil {
		// Exit with code 1 to indicate failure
		// Cobra already printed the error, so we don't need to print it again
		os.Exit(1)
	}
}

// init() is a special function that runs automatically when the package loads.
// It's perfect for setting up configuration before main() runs.
//
// Go Concept: Package Initialization
// Each package can have multiple init() functions that run in order.
// They run before main() and are great for setup tasks.
func init() {
	// Global flags available to all commands
	rootCmd.PersistentFlags().BoolP("verbose", "v", false, "Enable verbose output")
	rootCmd.PersistentFlags().BoolP("debug", "d", false, "Enable debug output with detailed logging")
	rootCmd.PersistentFlags().StringP("output", "o", "text", "Output format: text or json")

	// Bind the verbose flag to the util package
	// This allows any package to check if verbose mode is enabled
	rootCmd.PersistentPreRun = func(cmd *cobra.Command, args []string) {
		verbose, _ := cmd.Flags().GetBool("verbose")
		debug, _ := cmd.Flags().GetBool("debug")
		output, _ := cmd.Flags().GetString("output")

		// Set global flags in util package
		util.SetVerbose(verbose || debug) // Debug implies verbose
		util.SetDebug(debug)
		util.SetOutputFormat(output)
	}

	// Customize version output to include build metadata
	rootCmd.SetVersionTemplate(fmt.Sprintf(`{{with .Name}}{{printf "%%s " .}}{{end}}{{printf "version: %%s" .Version}}
Commit:     %s
Build Date: %s
`, Commit, BuildDate))
}
