package cmd

import (
	"github.com/spf13/cobra"
)

// databricksCmd is the parent command for all Databricks operations
var databricksCmd = &cobra.Command{
	Use:   "databricks",
	Short: "Databricks operations",
	Long: `Databricks workspace operations including authentication, cluster reporting, and service principal management.

Available subcommands:
  • login              - Authenticate with a Databricks workspace
  • cluster            - Cluster operations and reporting
  • service-principal  - Service principal operations and reporting`,
}

func init() {
	rootCmd.AddCommand(databricksCmd)
}
