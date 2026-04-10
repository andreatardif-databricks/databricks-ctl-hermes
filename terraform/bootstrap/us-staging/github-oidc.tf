# ==============================================================================
# GITHUB ACTIONS OIDC PROVIDER AND ROLE FOR BOOTSTRAP AUTOMATION
# ==============================================================================
# Uses the bootstrap gha-oidc module for standardized bootstrap management
# permissions. us-staging accesses the terraform state bucket cross-account
# from shared-infra.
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
  create_oidc_provider  = false # OIDC provider already exists in this account
  enable_kms_management = true  # For local state bucket encryption if needed

  # RDS Data API access for sync-db-users workflow (platform-db-dev, platform-db-stage)
  additional_policy_statements = [
    {
      Sid    = "RDSDescribe"
      Effect = "Allow"
      Action = [
        "rds:DescribeDBClusters",
      ]
      Resource = "arn:aws:rds:${local.region}:${local.account_id}:cluster:platform-db-*"
    },
    {
      Sid    = "RDSDataAPI"
      Effect = "Allow"
      Action = [
        "rds-data:ExecuteStatement",
      ]
      Resource = "arn:aws:rds:${local.region}:${local.account_id}:cluster:platform-db-*"
    },
    {
      Sid    = "RDSMasterSecret"
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue",
      ]
      Resource = "arn:aws:secretsmanager:${local.region}:${local.account_id}:secret:rds!cluster-*"
    },
  ]

  common_tags = local.common_tags
}
