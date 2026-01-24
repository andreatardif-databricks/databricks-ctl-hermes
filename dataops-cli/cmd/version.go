package cmd

import (
	"encoding/json"
	"fmt"

	"github.com/CrisisTextLine/dataops-cli/services/util"
	"github.com/spf13/cobra"
)

// versionCmd represents the version command
var versionCmd = &cobra.Command{
	Use:   "version",
	Short: "Display version information",
	Long: `Display version information including:
  • Semantic version
  • Git commit hash
  • Build date
  • Go version

This information is useful for bug reports and debugging.`,
	Run: func(cmd *cobra.Command, args []string) {
		outputFormat := util.GetOutputFormat()

		if outputFormat == "json" {
			// JSON output for programmatic use
			versionInfo := map[string]string{
				"version":    Version,
				"commit":     Commit,
				"build_date": BuildDate,
			}

			jsonBytes, err := json.MarshalIndent(versionInfo, "", "  ")
			if err != nil {
				util.PrintError("Failed to format version as JSON: %v", err)
				return
			}

			fmt.Println(string(jsonBytes))
		} else {
			// Human-readable text output
			fmt.Printf("dataops-cli version %s\n", Version)
			fmt.Printf("  Commit:     %s\n", Commit)
			fmt.Printf("  Build Date: %s\n", BuildDate)
		}
	},
}

func init() {
	// Register the version command with the root command
	rootCmd.AddCommand(versionCmd)
}
