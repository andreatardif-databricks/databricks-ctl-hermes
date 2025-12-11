# ==============================================================================
# US-STAGING BOOTSTRAP
# ==============================================================================
# This bootstrap uses shared modules for consistency:
#   - terraform/modules/storage     (S3 bucket for terraform state)
#   - terraform/modules/iam/role    (Spacelift deployment IAM role)
#
# NOTE: The other bootstrap folders (ctl-databricks, data-sandbox) currently use
# inline resources instead of modules. Modularizing those bootstraps requires
# terraform state migration (terraform state mv) and should be done with care.
# A future ticket will address migrating those bootstraps to use shared modules.
# ==============================================================================

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name

  common_tags = merge(var.common_tags, {
    Environment = var.environment
    Project     = var.project_name
    ManagedBy   = "terraform"
    Module      = "bootstrap"
  })
}
