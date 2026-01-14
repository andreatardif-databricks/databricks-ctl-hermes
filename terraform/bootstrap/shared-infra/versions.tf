terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # ==========================================================================
  # STATE MIGRATION INSTRUCTIONS
  # ==========================================================================
  # This bootstrap creates the S3 bucket it wants to store state in.
  # Follow this two-phase approach:
  #
  # PHASE 1 - Initial apply (local state):
  #   tofu init
  #   tofu apply   # Creates bucket + Spacelift role
  #
  # PHASE 2 - Migrate to S3:
  #   1. Uncomment the backend block below
  #   2. Run: tofu init -migrate-state
  #   3. Confirm migration when prompted
  #   4. Delete local state files: rm terraform.tfstate*
  #   5. Commit the uncommented backend block
  # ==========================================================================

  # backend "s3" {
  #   bucket  = "hermes-shared-infra-terraform-state"
  #   key     = "bootstrap/shared-infra/terraform.tfstate"
  #   region  = "us-east-1"
  #   encrypt = true
  # }
}
