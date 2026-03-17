# ==============================================================================
# GITHUB ACTIONS OIDC PROVIDER AND ROLE FOR BOOTSTRAP AUTOMATION
# ==============================================================================
# Uses the bootstrap gha-oidc module for standardized bootstrap management
# permissions, plus additional ECR/Lambda permissions for app deployments.
#
# NOTE: The initial creation of this OIDC role must be done manually (one-time).
# After that, updates to this bootstrap (including the OIDC role) can be managed
# via GitHub Actions.

module "github_oidc" {
  source = "../../modules/bootstrap/gha-oidc"
  count  = var.create_github_oidc_provider ? 1 : 0

  # Naming
  name_prefix  = "${var.project_name}-${var.environment}"
  project_name = var.project_name
  environment  = var.environment
  region       = local.region
  account_id   = local.account_id

  # GitHub configuration
  github_org   = "CrisisTextLine"
  github_repos = ["hermes", "forge"] # forge hosts application code and GHA CI/CD workflows

  # State bucket configuration - cross-account access to shared-infra bucket
  is_state_bucket_owner = false
  state_bucket_name     = "hermes-shared-infra-terraform-state"

  # Features
  create_oidc_provider  = true
  enable_kms_management = true

  # Additional permissions for app deployments (ECR, Lambda)
  additional_policy_statements = [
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
        "ecr:ListImages"
      ]
      Resource = "arn:aws:ecr:${local.region}:${local.account_id}:repository/${var.project_name}-${var.environment}-*"
    },
    {
      Sid    = "LambdaUpdate"
      Effect = "Allow"
      Action = [
        "lambda:GetFunction",
        "lambda:UpdateFunctionCode",
        "lambda:GetFunctionConfiguration"
      ]
      Resource = "arn:aws:lambda:${local.region}:${local.account_id}:function:${var.project_name}-${var.environment}-*"
    }
  ]

  common_tags = local.common_tags
}
