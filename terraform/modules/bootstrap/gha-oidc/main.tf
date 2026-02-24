# ==============================================================================
# BOOTSTRAP GHA OIDC MODULE
# ==============================================================================
# Reusable module for GitHub Actions OIDC authentication in bootstrap folders.
# Wraps the base oidc/github module with standard bootstrap IAM permissions.
#
# This module handles two scenarios:
# 1. State bucket owner (shared-infra) - has direct S3 bucket management permissions
# 2. Cross-account access (all other accounts) - has cross-account S3 state access
#
# Usage:
#   module "github_oidc" {
#     source = "../../../modules/bootstrap/gha-oidc"
#     name_prefix           = "hermes-us-east-1"
#     project_name          = "hermes"
#     environment           = "us-staging"
#     region                = "us-east-1"
#     account_id            = "092841053073"
#     github_org            = "CrisisTextLine"
#     github_repos          = ["hermes"]
#     state_bucket_name     = "hermes-shared-infra-terraform-state"
#     is_state_bucket_owner = false
#     enable_kms_management = true
#   }

locals {
  # Build the IAM policy for bootstrap management
  # Using flatten() with for expression to handle conditional KMS statements
  base_policy_statements = flatten([
    # Terraform State Access
    local.state_access_statements,
    # IAM Management
    local.iam_statements,
    # OIDC Provider Management
    local.oidc_statements,
    # S3 Bucket Management
    local.s3_management_statements,
    # KMS Management (optional) - use for expression to avoid tuple type mismatch
    [for stmt in local.kms_statements : stmt if var.enable_kms_management],
    # Secrets Management (optional) - same pattern as KMS
    [for stmt in local.secrets_management_statements : stmt if var.enable_secrets_management],
    # CloudWatch and STS (always included)
    local.monitoring_statements
  ])

  # Combine base statements with any additional statements
  # Filter out null values from additional statements (e.g., Condition = null)
  all_policy_statements = concat(
    local.base_policy_statements,
    [for stmt in var.additional_policy_statements : {
      for k, v in stmt : k => v if v != null
    }]
  )

  # Final IAM policy document
  iam_policy_json = jsonencode({
    Version   = "2012-10-17"
    Statement = local.all_policy_statements
  })

  # --------------------------------------------------------------------------
  # State Access Statements
  # --------------------------------------------------------------------------
  state_access_statements = var.is_state_bucket_owner ? [
    # Owner account - direct access to state bucket with bootstrap and spacelift prefixes
    {
      Sid    = "TerraformStateAccess"
      Effect = "Allow"
      Action = [
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject",
        "s3:ListBucket",
        "s3:GetBucketLocation"
      ]
      Resource = [
        "arn:aws:s3:::${var.state_bucket_name}",
        "arn:aws:s3:::${var.state_bucket_name}/bootstrap/*",
        "arn:aws:s3:::${var.state_bucket_name}/spacelift/*"
      ]
    }
    ] : [
    # Cross-account access to shared-infra state bucket
    {
      Sid    = "TerraformStateAccess"
      Effect = "Allow"
      Action = [
        "s3:GetObject",
        "s3:PutObject",
        "s3:DeleteObject",
        "s3:ListBucket",
        "s3:GetBucketLocation"
      ]
      Resource = [
        "arn:aws:s3:::${var.state_bucket_name}",
        "arn:aws:s3:::${var.state_bucket_name}/bootstrap/${var.environment}/*",
        "arn:aws:s3:::${var.state_bucket_name}/spacelift/${var.environment}/*"
      ]
    }
  ]

  # --------------------------------------------------------------------------
  # IAM Management Statements
  # --------------------------------------------------------------------------
  iam_statements = [
    {
      Sid    = "IAMManagement"
      Effect = "Allow"
      Action = [
        "iam:CreateRole",
        "iam:DeleteRole",
        "iam:GetRole",
        "iam:UpdateRole",
        "iam:TagRole",
        "iam:UntagRole",
        "iam:ListRoleTags",
        "iam:PutRolePolicy",
        "iam:GetRolePolicy",
        "iam:DeleteRolePolicy",
        "iam:ListRolePolicies",
        "iam:AttachRolePolicy",
        "iam:DetachRolePolicy",
        "iam:ListAttachedRolePolicies",
        "iam:UpdateAssumeRolePolicy",
        "iam:ListInstanceProfilesForRole"
      ]
      Resource = [
        "arn:aws:iam::${var.account_id}:role/${var.project_name}-*"
      ]
    }
  ]

  # --------------------------------------------------------------------------
  # OIDC Provider Management Statements
  # --------------------------------------------------------------------------
  oidc_statements = [
    {
      Sid    = "OIDCProviderManagement"
      Effect = "Allow"
      Action = [
        "iam:CreateOpenIDConnectProvider",
        "iam:DeleteOpenIDConnectProvider",
        "iam:GetOpenIDConnectProvider",
        "iam:UpdateOpenIDConnectProviderThumbprint",
        "iam:TagOpenIDConnectProvider",
        "iam:UntagOpenIDConnectProvider",
        "iam:ListOpenIDConnectProviderTags"
      ]
      Resource = [
        "arn:aws:iam::${var.account_id}:oidc-provider/token.actions.githubusercontent.com"
      ]
    }
  ]

  # --------------------------------------------------------------------------
  # S3 Bucket Management Statements
  # --------------------------------------------------------------------------
  s3_management_statements = [
    {
      Sid    = "S3BucketManagement"
      Effect = "Allow"
      Action = [
        "s3:CreateBucket",
        "s3:DeleteBucket",
        "s3:GetBucketPolicy",
        "s3:PutBucketPolicy",
        "s3:DeleteBucketPolicy",
        "s3:GetBucketAcl",
        "s3:PutBucketAcl",
        "s3:GetBucketVersioning",
        "s3:PutBucketVersioning",
        "s3:GetBucketEncryption",
        "s3:PutBucketEncryption",
        "s3:GetEncryptionConfiguration",
        "s3:PutEncryptionConfiguration",
        "s3:GetBucketPublicAccessBlock",
        "s3:PutBucketPublicAccessBlock",
        "s3:GetBucketLifecycleConfiguration",
        "s3:PutBucketLifecycleConfiguration",
        "s3:GetLifecycleConfiguration",
        "s3:PutLifecycleConfiguration",
        "s3:GetBucketTagging",
        "s3:PutBucketTagging",
        "s3:GetBucketCors",
        "s3:PutBucketCors",
        "s3:GetBucketWebsite",
        "s3:PutBucketWebsite",
        "s3:GetBucketLogging",
        "s3:PutBucketLogging",
        "s3:GetBucketNotification",
        "s3:PutBucketNotification",
        "s3:GetReplicationConfiguration",
        "s3:PutReplicationConfiguration",
        "s3:GetBucketObjectLockConfiguration",
        "s3:PutBucketObjectLockConfiguration",
        "s3:GetAccelerateConfiguration",
        "s3:PutAccelerateConfiguration",
        "s3:GetBucketRequestPayment",
        "s3:PutBucketRequestPayment",
        "s3:ListBucket",
        "s3:GetBucketLocation"
      ]
      Resource = [
        "arn:aws:s3:::${var.project_name}-${var.environment}-*"
      ]
    }
  ]

  # --------------------------------------------------------------------------
  # KMS Management Statements (optional)
  # --------------------------------------------------------------------------
  kms_statements = [
    {
      Sid    = "KMSManagement"
      Effect = "Allow"
      Action = [
        "kms:CreateKey",
        "kms:DescribeKey",
        "kms:GetKeyPolicy",
        "kms:GetKeyRotationStatus",
        "kms:ListResourceTags",
        "kms:ScheduleKeyDeletion",
        "kms:TagResource",
        "kms:UntagResource",
        "kms:EnableKeyRotation",
        "kms:DisableKeyRotation",
        "kms:PutKeyPolicy",
        "kms:CreateAlias",
        "kms:DeleteAlias",
        "kms:UpdateAlias",
        "kms:ListAliases"
      ]
      Resource = "*"
      Condition = {
        StringEquals = {
          "aws:ResourceTag/Project" = var.project_name
        }
      }
    },
    {
      Sid    = "KMSAliasManagement"
      Effect = "Allow"
      Action = [
        "kms:CreateAlias",
        "kms:DeleteAlias",
        "kms:UpdateAlias"
      ]
      Resource = [
        "arn:aws:kms:${var.region}:${var.account_id}:alias/${var.project_name}-*"
      ]
    }
  ]

  # --------------------------------------------------------------------------
  # Secrets Management Statements (optional)
  # --------------------------------------------------------------------------
  secrets_management_statements = [
    {
      Sid      = "AllowListSecrets"
      Effect   = "Allow"
      Action   = ["secretsmanager:ListSecrets"]
      Resource = "*"
    },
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
      Resource = "*"
    }
  ]

  # --------------------------------------------------------------------------
  # Monitoring and Utility Statements
  # --------------------------------------------------------------------------
  monitoring_statements = [
    {
      Sid    = "CloudWatchLogs"
      Effect = "Allow"
      Action = [
        "logs:DescribeLogGroups",
        "logs:DescribeLogStreams"
      ]
      Resource = "*"
    },
    {
      Sid    = "STSAccess"
      Effect = "Allow"
      Action = [
        "sts:GetCallerIdentity"
      ]
      Resource = "*"
    }
  ]
}

# Wrap the base oidc/github module
module "github_oidc" {
  source = "../../oidc/github"

  name_prefix          = var.name_prefix
  github_org           = var.github_org
  github_repos         = var.github_repos
  create_oidc_provider = var.create_oidc_provider
  iam_policy_json      = local.iam_policy_json
  common_tags          = var.common_tags
}
