# ==============================================================================
# GITHUB ACTIONS OIDC PROVIDER AND ROLE FOR BOOTSTRAP AUTOMATION
# ==============================================================================
# Uses the bootstrap gha-oidc module for standardized bootstrap management
# permissions, plus ECR/Lambda/SSM/Secrets permissions for app deployments.
#
# GitHub Actions will use this to:
# - Build and push Docker images to ECR (Lambda container images)
# - Update Lambda function code
# - Access SSM Parameter Store for Lambda configuration
# - Access Secrets Manager for Databricks credentials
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
  create_oidc_provider  = true # This account owns the OIDC provider
  enable_kms_management = true

  # Additional permissions for app deployments (ECR, Lambda, SSM, Secrets Manager)
  additional_policy_statements = [
    # Local state bucket object access - for ctl-databricks subfolders (ctl-dev, ctl-prod, etc.)
    {
      Sid    = "LocalTerraformStateAccess"
      Effect = "Allow"
      Action = [
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject",
        "s3:ListBucket",
        "s3:GetBucketLocation"
      ]
      Resource = [
        "arn:aws:s3:::hermes-ctl-databricks-terraform-state",
        "arn:aws:s3:::hermes-ctl-databricks-terraform-state/*"
      ]
    },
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
        "lambda:GetFunctionUrlConfig",
        "lambda:InvokeFunction"
      ]
      Resource = [
        "arn:aws:lambda:${local.region}:${local.account_id}:function:${var.project_name}-${var.environment}-*",
        "arn:aws:lambda:${local.region}:${local.account_id}:function:ctl-dev-*",
        "arn:aws:lambda:${local.region}:${local.account_id}:function:ctl-stage-*",
        "arn:aws:lambda:${local.region}:${local.account_id}:function:ctl-prod-*"
      ]
    },
    # Note: CloudWatchLogs is already included in base gha-oidc module
    # SSM Parameter Store - for reading Lambda configuration parameters
    {
      Sid    = "SSMParameterAccess"
      Effect = "Allow"
      Action = [
        "ssm:GetParameter",
        "ssm:GetParameters"
      ]
      Resource = [
        # Router API key ARNs
        "arn:aws:ssm:${local.region}:${local.account_id}:parameter/ctl-dev-*/api/v*/router/*",
        "arn:aws:ssm:${local.region}:${local.account_id}:parameter/ctl-stage-*/api/v*/router/*",
        "arn:aws:ssm:${local.region}:${local.account_id}:parameter/ctl-prod-*/api/v*/router/*",
        # Endpoint URLs
        "arn:aws:ssm:${local.region}:${local.account_id}:parameter/ctl-dev-*/api/v*/*/endpoint_url",
        "arn:aws:ssm:${local.region}:${local.account_id}:parameter/ctl-stage-*/api/v*/*/endpoint_url",
        "arn:aws:ssm:${local.region}:${local.account_id}:parameter/ctl-prod-*/api/v*/*/endpoint_url",
        # Endpoint bearer token ARNs
        "arn:aws:ssm:${local.region}:${local.account_id}:parameter/ctl-dev-*/api/v*/*/endpoint_bearer_token_link",
        "arn:aws:ssm:${local.region}:${local.account_id}:parameter/ctl-stage-*/api/v*/*/endpoint_bearer_token_link",
        "arn:aws:ssm:${local.region}:${local.account_id}:parameter/ctl-prod-*/api/v*/*/endpoint_bearer_token_link"
      ]
    },
    # Secrets Manager - for reading router API keys and endpoint tokens
    {
      Sid    = "SecretsManagerAPIAccess"
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue"
      ]
      Resource = [
        # Router API keys
        "arn:aws:secretsmanager:${local.region}:${local.account_id}:secret:ctl-dev-*/api/v*/router/*",
        "arn:aws:secretsmanager:${local.region}:${local.account_id}:secret:ctl-stage-*/api/v*/router/*",
        "arn:aws:secretsmanager:${local.region}:${local.account_id}:secret:ctl-prod-*/api/v*/router/*"
      ]
    },
    # Secrets Manager - for Databricks credentials access (scoped to specific ARNs)
    # Note: ListSecrets and bootstrap secret lifecycle are now in the gha-oidc module
    {
      Sid      = "AllowReadDatabricksSecrets"
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      Resource = local.databricks_secret_arns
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
  from = module.github_oidc[0].aws_iam_openid_connect_provider.github[0]
  to   = module.github_oidc[0].module.github_oidc.aws_iam_openid_connect_provider.github[0]
}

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
