package cmd

import (
	"encoding/json"
	"fmt"
	"os"
	"os/exec"

	"github.com/spf13/cobra"

	"github.com/CrisisTextLine/dataops-cli/services/aws"
	"github.com/CrisisTextLine/dataops-cli/services/databricks"
	"github.com/CrisisTextLine/dataops-cli/services/util"
)

// tokenCmd represents the parent `workspace-token` command
var tokenCmd = &cobra.Command{
	Use:   "workspace-token",
	Short: "Manage and validate Databricks workspace tokens",
	Long: `Manage and validate Databricks workspace tokens.

This command provides subcommands to validate
Databricks workspace tokens with AWS Secrets Manager integration.`,
}

// Go Concept: Package-level Variables
// These variables store flag values. They're declared at package level
// so they can be accessed by both the command and the init() function.
var (
	validateSecretName string
	validateAWSProfile string
)

// tokenValidateCmd represents `dataops-cli workspace-token validate`
var tokenValidateCmd = &cobra.Command{
	Use:   "validate",
	Short: "Validate Databricks tokens with AWS Secrets Manager",
	Long: `Validate a Databricks workspace token with the token stored in AWS Secrets Manager
and validate that the stored token is actually working.

This command automatically determines the Databricks profile by looking up the workspace
host from the AWS secret in your ~/.databrickscfg file.

This command:
  1. Ensures AWS authentication (logs in if needed)
  2. Gets the workspace configuration from AWS Secrets Manager
  3. Finds the matching Databricks profile from ~/.databrickscfg
  4. Validates that the stored token works against Databricks API

This helps detect expired, revoked, or out-of-sync tokens.

Example:
  dataops-cli workspace-token validate \
    --secret-name databricks/workspace-tf-tokens/ctl-dev-us-east-1 \
    --aws-profile ctl-databricks-sso-administrator-access`,
	RunE: func(cmd *cobra.Command, args []string) error {
		// Validate required flags
		if validateSecretName == "" {
			return util.ValidationError("--secret-name flag is required", nil)
		}
		if validateAWSProfile == "" {
			return util.ValidationError("--aws-profile flag is required", nil)
		}

		// Check output format for JSON mode
		outputFormat := util.GetOutputFormat()
		isJSON := outputFormat == "json"

		// Step 0: Check AWS authentication
		if !isJSON {
			util.Step(0, "Checking AWS authentication")
		}
		util.Debug("Checking AWS authentication for profile: %s", validateAWSProfile)

		checkCmd := exec.Command("aws", "sts", "get-caller-identity", "--profile", validateAWSProfile)
		err := checkCmd.Run()
		if err != nil {
			// Not authenticated, need to login
			if !isJSON {
				util.Info("Not authenticated, running AWS SSO login")
			}
			util.Debug("Running aws sso login for profile: %s", validateAWSProfile)

			loginCmd := exec.Command("aws", "sso", "login", "--profile", validateAWSProfile)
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

		if !isJSON {
			util.Separator()
		}

		// Display header (only in text mode)
		if !isJSON {
			util.Header("Token Validation")
		}

		// Step 1: Get AWS secret to determine workspace
		if !isJSON {
			util.Step(1, "Getting AWS secret")
		}
		util.Debug("Getting secret from AWS: %s (profile: %s)", validateSecretName, validateAWSProfile)

		// Create AWS client
		awsClient, err := aws.NewClient(cmd.Context(), validateAWSProfile)
		if err != nil {
			if !isJSON {
				util.Error("Failed to create AWS client: %v", err)
			}
			return err
		}

		// Get secret data
		secretData, err := awsClient.GetSecret(cmd.Context(), validateSecretName)
		if err != nil {
			if !isJSON {
				util.Error("Failed to get AWS secret: %v", err)
			}
			return err
		}

		workspaceHost := secretData.GetHost()
		if !isJSON {
			util.Success("Retrieved AWS secret")
			util.KeyValue("Workspace Host", workspaceHost)
			util.Separator()
		}

		// Step 2: Find Databricks profile for this workspace
		if !isJSON {
			util.Step(2, "Finding Databricks profile")
		}
		util.Debug("Finding Databricks profile for host: %s", workspaceHost)

		compareProfile, err := databricks.GetProfileByHost(workspaceHost)
		if err != nil {
			if !isJSON {
				util.Error("Failed to find Databricks profile for host %s: %v", workspaceHost, err)
			}
			return err
		}

		if !isJSON {
			util.Success("Found Databricks profile: %s", compareProfile)
			util.Separator()
		}

		// Step 3: Validate stored token
		if !isJSON {
			util.Step(3, "Validating stored token")
		}
		util.Debug("Validating token from AWS Secrets Manager")

		storedToken := secretData.GetToken()
		tokenValid := true
		var validationError error

		err = databricks.ValidateDatabricksToken(storedToken, secretData.GetHost())
		if err != nil {
			tokenValid = false
			validationError = err
			util.Debug("Stored token validation failed: %v", err)
		} else {
			util.Debug("Stored token validation successful")
		}

		if !isJSON {
			if tokenValid {
				util.Success("✅ Stored token is VALID")
			} else {
				util.Error("❌ Stored token is INVALID: %v", validationError)
			}
			util.Separator()

			// Show validation summary under Step 3
			util.PrintInfo(util.EmojiInfo, "Validation Summary:")
			util.KeyValue("Databricks Profile", compareProfile)
			util.KeyValue("AWS Profile", validateAWSProfile)
			util.KeyValue("Secret Name", validateSecretName)
			util.KeyValue("Workspace Host", secretData.GetHost())
			if tokenValid {
				util.KeyValue("Stored Token Status", "Valid")
				util.KeyValue("Status", "Token is working and can be used for API access")
			} else {
				util.KeyValue("Stored Token Status", "Invalid/Expired")
				util.KeyValue("Validation Error", validationError.Error())
				util.Separator()
				util.PrintInfo(util.EmojiRocket, "Recommendation:")
				util.Info("The stored token has expired or been revoked. Update the secret with a valid token.")
			}
			util.Separator()
		}

		// Display results based on output format
		if isJSON {
			// JSON output for programmatic use
			outputData := map[string]interface{}{
				"databricks_profile": compareProfile,
				"aws_profile":        validateAWSProfile,
				"secret_name":        validateSecretName,
				"workspace_host":     secretData.GetHost(),
				"stored_token_valid": tokenValid,
			}
			if !tokenValid {
				outputData["validation_error"] = validationError.Error()
			}
			jsonBytes, err := json.MarshalIndent(outputData, "", "  ")
			if err != nil {
				return util.ValidationError("failed to format output as JSON", err)
			}
			fmt.Println(string(jsonBytes))
		} else {
			// Simple final status message
			if tokenValid {
				util.Success("✅ Token validation completed successfully!")
			} else {
				util.PrintError("❌ Token validation failed!")
			}
		}

		return nil
	},
}

func init() {
	// Attach `validate` as a subcommand of `workspace-token`
	tokenCmd.AddCommand(tokenValidateCmd)

	// Attach `workspace-token` under the root command
	rootCmd.AddCommand(tokenCmd)

	// Add flags to `workspace-token validate`
	tokenValidateCmd.Flags().StringVar(
		&validateSecretName,
		"secret-name",
		"",
		"AWS Secrets Manager secret name (e.g. databricks/workspace-tf-tokens/ctl-dev-us-east-1)",
	)
	tokenValidateCmd.Flags().StringVar(
		&validateAWSProfile,
		"aws-profile",
		"",
		"AWS profile name from ~/.aws/config (e.g. ctl-databricks-sso-administrator-access)",
	)

	// Mark required flags
	tokenValidateCmd.MarkFlagRequired("secret-name")
	tokenValidateCmd.MarkFlagRequired("aws-profile")
}
