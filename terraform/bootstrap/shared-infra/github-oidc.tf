# ==============================================================================
# GITHUB ACTIONS OIDC PROVIDER AND ROLE FOR BOOTSTRAP AUTOMATION
# ==============================================================================
# Uses the bootstrap gha-oidc module for standardized bootstrap management
# permissions. shared-infra owns the terraform state bucket, so it has
# direct bucket management permissions.
#
# NOTE: The initial creation of this OIDC role must be done manually (one-time).
# After that, updates to this bootstrap (including the OIDC role) can be managed
# via GitHub Actions.

module "github_oidc" {
  source = "../../modules/bootstrap/gha-oidc"
  count  = var.create_github_oidc_provider ? 1 : 0

  # Naming
  name_prefix  = "${var.project_name}-${local.region}"
  project_name = var.project_name
  environment  = var.environment
  region       = local.region
  account_id   = local.account_id

  # GitHub configuration
  github_org   = var.github_org
  github_repos = var.github_repos

  # State bucket configuration - shared-infra OWNS the state bucket
  is_state_bucket_owner = true
  state_bucket_name     = "${var.project_name}-${var.environment}-terraform-state"

  # Features
  create_oidc_provider  = false # OIDC provider already exists in this account
  enable_kms_management = false # State bucket uses AES256

  common_tags = local.common_tags
}
