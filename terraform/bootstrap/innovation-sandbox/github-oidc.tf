# ==============================================================================
# GITHUB ACTIONS OIDC PROVIDER AND ROLE FOR BOOTSTRAP AUTOMATION
# ==============================================================================
# Uses the bootstrap gha-oidc module for standardized bootstrap management
# permissions.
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

  additional_policy_statements = [
    {
      Sid    = "EKSDescribeForBootstrap"
      Effect = "Allow"
      Action = [
        "eks:DescribeCluster",
      ]
      Resource = "arn:aws:eks:${local.region}:${local.account_id}:cluster/*"
    },
    {
      Sid      = "ECRAuthentication"
      Effect   = "Allow"
      Action   = ["ecr:GetAuthorizationToken"]
      Resource = "*"
    },
    {
      Sid    = "ECRPushPull"
      Effect = "Allow"
      Action = [
        "ecr:BatchCheckLayerAvailability",
        "ecr:CompleteLayerUpload",
        "ecr:InitiateLayerUpload",
        "ecr:PutImage",
        "ecr:UploadLayerPart",
        "ecr:BatchGetImage",
        "ecr:GetDownloadUrlForLayer",
        "ecr:DescribeRepositories",
        "ecr:DescribeImages",
        "ecr:ListImages",
      ]
      Resource = "arn:aws:ecr:${local.region}:${local.account_id}:repository/hermes-innovation-sandbox-*"
    }
  ]

  common_tags = local.common_tags
}
