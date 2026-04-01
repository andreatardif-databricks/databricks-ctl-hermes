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

  # Additional permissions for Lambda deployments and smoke tests
  additional_policy_statements = [
    # Lambda Update - for updating Lambda function code (zip upload) and smoke tests
    # Scoped via resource tags instead of name patterns (no naming convention)
    {
      Sid    = "LambdaUpdate"
      Effect = "Allow"
      Action = [
        "lambda:GetFunction",
        "lambda:UpdateFunctionCode",
        "lambda:GetFunctionConfiguration",
        "lambda:InvokeFunction"
      ]
      Resource = [
        "arn:aws:lambda:${local.region}:${local.account_id}:function:*"
      ]
      Condition = {
        StringEquals = {
          "aws:ResourceTag/Project"     = "hermes"
          "aws:ResourceTag/Environment" = "prod"
          "aws:ResourceTag/Component"   = "convosim-lambda"
        }
      }
    },
    # Lambda Versioning - publish, list, and cleanup immutable versions (DATA-1913)
    # Scoped via resource tags (same ABAC pattern as LambdaUpdate)
    {
      Sid    = "LambdaVersioning"
      Effect = "Allow"
      Action = [
        "lambda:PublishVersion",
        "lambda:ListVersionsByFunction",
        "lambda:DeleteFunction",
        "lambda:GetAlias",
        "lambda:UpdateAlias"
      ]
      Resource = [
        "arn:aws:lambda:${local.region}:${local.account_id}:function:*"
      ]
      Condition = {
        StringEquals = {
          "aws:ResourceTag/Project"     = "hermes"
          "aws:ResourceTag/Environment" = "prod"
          "aws:ResourceTag/Component"   = "convosim-lambda"
        }
      }
    },
    # SSM Parameter Store - read access for ConvoSim Lambda smoke tests
    # Scoped via resource tags (ABAC) instead of ARN patterns
    {
      Sid    = "SSMGetParameter"
      Effect = "Allow"
      Action = [
        "ssm:GetParameter"
      ]
      Resource = [
        "arn:aws:ssm:${local.region}:${local.account_id}:parameter/*"
      ]
      Condition = {
        StringEquals = {
          "aws:ResourceTag/Project"     = "hermes"
          "aws:ResourceTag/Environment" = "prod"
          "aws:ResourceTag/Component"   = "convosim-lambda"
        }
      }
    }
  ]

  common_tags = local.common_tags
}
