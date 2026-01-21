# ==============================================================================
# GITHUB ACTIONS OIDC PROVIDER AND ROLE FOR BOOTSTRAP AUTOMATION
# ==============================================================================
# Uses the bootstrap gha-oidc module for standardized bootstrap management
# permissions, plus additional ECR/Lambda/Secrets permissions for app deployments.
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

  # Additional permissions for app deployments (ECR, Lambda, Secrets Manager)
  additional_policy_statements = [
    # ECR Authentication - required for docker login
    {
      Sid      = "ECRAuthentication"
      Effect   = "Allow"
      Action   = ["ecr:GetAuthorizationToken"]
      Resource = ["*"]
    },
    # ECR Push/Pull - for Lambda container images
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
      Resource = ["arn:aws:ecr:${local.region}:${local.account_id}:repository/${var.project_name}-${var.environment}-*"]
    },
    # Lambda Update - for updating Lambda function code after image push
    {
      Sid    = "LambdaUpdate"
      Effect = "Allow"
      Action = [
        "lambda:GetFunction",
        "lambda:UpdateFunctionCode",
        "lambda:GetFunctionConfiguration",
        "lambda:InvokeFunction"
      ]
      Resource = ["arn:aws:lambda:${local.region}:${local.account_id}:function:${var.project_name}-${var.environment}-*"]
    },
    # CloudWatch Logs - for viewing Lambda logs
    {
      Sid    = "CloudWatchLogs"
      Effect = "Allow"
      Action = [
        "logs:DescribeLogGroups",
        "logs:DescribeLogStreams"
      ]
      Resource = ["*"]
    },
    # Secrets Manager - for Databricks credentials access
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
