# ==============================================================================
# GITHUB ACTIONS OIDC PROVIDER AND ROLE FOR BOOTSTRAP AUTOMATION
# ==============================================================================
# Uses the bootstrap gha-oidc module for standardized bootstrap management
# permissions (including Secrets Manager lifecycle), plus scoped read access
# for Databricks credentials.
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

  # Additional permissions for Secrets Manager access and Lambda deployments
  # Note: ListSecrets and bootstrap secret lifecycle are now in the gha-oidc module
  additional_policy_statements = [
    # Lambda Update - for updating Lambda function code (zip upload)
    # Scoped via resource tags instead of name patterns (no naming convention)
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
        "arn:aws:lambda:${local.region}:${local.account_id}:function:*"
      ]
      Condition = {
        StringEquals = {
          "aws:ResourceTag/Project"     = "hermes"
          "aws:ResourceTag/Environment" = "preprod"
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
          "aws:ResourceTag/Environment" = "preprod"
          "aws:ResourceTag/Component"   = "convosim-lambda"
        }
      }
    },
    # Secrets Manager - for Databricks credentials access (scoped to specific ARNs)
    {
      Sid       = "AllowReadDatabricksSecrets"
      Effect    = "Allow"
      Action    = ["secretsmanager:GetSecretValue", "secretsmanager:DescribeSecret"]
      Resource  = local.databricks_secret_arns
      Condition = {}
    },
    # RDS Data API - for CDC user setup workflow (execute SQL on Aurora clusters)
    {
      Sid    = "RDSDataAPIAccess"
      Effect = "Allow"
      Action = [
        "rds-data:ExecuteStatement",
        "rds-data:BatchExecuteStatement"
      ]
      Resource = [
        "arn:aws:rds:${local.region}:${local.account_id}:cluster:hermes-*"
      ]
      Condition = {}
    },
    # RDS Describe - needed to look up cluster ARN and master secret ARN
    {
      Sid    = "RDSDescribeClusters"
      Effect = "Allow"
      Action = [
        "rds:DescribeDBClusters"
      ]
      Resource = [
        "arn:aws:rds:${local.region}:${local.account_id}:cluster:hermes-*"
      ]
      Condition = {}
    },
    # Secrets Manager - read master user secret for RDS Data API authentication
    {
      Sid    = "RDSMasterSecretAccess"
      Effect = "Allow"
      Action = [
        "secretsmanager:GetSecretValue"
      ]
      Resource = [
        "arn:aws:secretsmanager:${local.region}:${local.account_id}:secret:rds!cluster-*"
      ]
      Condition = {}
    },
    # Secrets Manager - create/update DB user credentials (e.g. pipeline_rw_native DSN)
    {
      Sid    = "DBUserCredentialsManage"
      Effect = "Allow"
      Action = [
        "secretsmanager:PutSecretValue",
        "secretsmanager:DescribeSecret"
      ]
      Resource = [
        "arn:aws:secretsmanager:${local.region}:${local.account_id}:secret:hermes-*"
      ]
      Condition = {}
    },
    # ECR - build and push container images (e.g. custom Datadog Agent for Redpanda monitoring)
    {
      Sid    = "ECRAuth"
      Effect = "Allow"
      Action = [
        "ecr:GetAuthorizationToken"
      ]
      Resource  = ["*"]
      Condition = {}
    },
    {
      Sid    = "ECRPushPull"
      Effect = "Allow"
      Action = [
        "ecr:BatchCheckLayerAvailability",
        "ecr:GetDownloadUrlForLayer",
        "ecr:BatchGetImage",
        "ecr:PutImage",
        "ecr:InitiateLayerUpload",
        "ecr:UploadLayerPart",
        "ecr:CompleteLayerUpload",
        "ecr:DescribeRepositories",
        "ecr:ListImages"
      ]
      Resource = [
        "arn:aws:ecr:${local.region}:${local.account_id}:repository/hermes-*"
      ]
      Condition = {}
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
