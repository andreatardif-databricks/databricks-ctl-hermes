# ==============================================================================
# GITHUB ACTIONS OIDC PROVIDER AND ROLE FOR BOOTSTRAP AUTOMATION
# ==============================================================================
# Uses the bootstrap gha-oidc module for standardized bootstrap management
# permissions, plus Secrets Manager access for:
# - Databricks credentials (read-only)
# - Bootstrap secret creation (create/describe/tag/delete for Terraform lifecycle)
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

  # State bucket configuration - cross-account access to shared-infra bucket
  is_state_bucket_owner = false
  state_bucket_name     = "hermes-shared-infra-terraform-state"

  # Features
  create_oidc_provider  = var.create_oidc_provider
  enable_kms_management = true

  # Additional permissions for Secrets Manager access
  additional_policy_statements = [
    # Read-only access for Databricks secrets
    {
      Sid      = "AllowReadDatabricksSecrets"
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      Resource = local.databricks_secret_arns
    },
    {
      Sid      = "AllowListSecrets"
      Effect   = "Allow"
      Action   = ["secretsmanager:ListSecrets"]
      Resource = ["*"]
    },
    # Minimum permissions for Terraform to manage bootstrap secrets lifecycle
    {
      Sid    = "AllowBootstrapSecretManagement"
      Effect = "Allow"
      Action = [
        "secretsmanager:CreateSecret",
        "secretsmanager:DescribeSecret",
        "secretsmanager:UpdateSecret",
        "secretsmanager:DeleteSecret",
        "secretsmanager:PutSecretValue",
        "secretsmanager:GetSecretValue",
        "secretsmanager:GetResourcePolicy",
        "secretsmanager:TagResource"
      ]
      Resource = ["*"]
    }
  ]

  common_tags = local.common_tags
}

# ==============================================================================
# STATE MIGRATION - moved blocks for transitioning from old to new module
# ==============================================================================
# These moved blocks handle the state migration from the old modules/oidc/github
# module to the new modules/bootstrap/gha-oidc wrapper module.

moved {
  from = module.github_oidc[0].aws_iam_role.github_actions
  to   = module.github_oidc[0].module.github_oidc.aws_iam_role.github_actions
}

moved {
  from = module.github_oidc[0].aws_iam_role_policy.github_actions
  to   = module.github_oidc[0].module.github_oidc.aws_iam_role_policy.github_actions
}

moved {
  from = module.github_oidc[0].data.aws_caller_identity.current
  to   = module.github_oidc[0].module.github_oidc.data.aws_caller_identity.current
}
