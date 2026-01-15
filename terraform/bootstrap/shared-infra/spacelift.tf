# ==============================================================================
# SPACELIFT DEPLOYMENT ROLE
# ==============================================================================
# Uses the shared IAM role module to create Spacelift deployment role
# See: terraform/modules/iam/role/
#
# Role Name: hermes-shared-infra-spacelift-deploy
#
# This role is used by Spacelift stacks that manage resources in shared-infra,
# such as Datadog indexes and RBAC configuration.

locals {
  spacelift_role_name = "${var.project_name}-${var.environment}-spacelift-deploy"

  # Spacelift account ID for assume role trust
  spacelift_account_id = "324880187172"

  # Custom policy for Spacelift deployment in shared-infra
  # Minimal permissions since most resources are managed via Datadog provider
  spacelift_custom_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "S3StateAccess"
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = [
          "arn:aws:s3:::${var.project_name}-${var.environment}-terraform-state",
          "arn:aws:s3:::${var.project_name}-${var.environment}-terraform-state/*"
        ]
      },
      {
        Sid    = "STSIdentity"
        Effect = "Allow"
        Action = [
          "sts:GetCallerIdentity"
        ]
        Resource = "*"
      },
      {
        Sid    = "IAMReadOnly"
        Effect = "Allow"
        Action = [
          "iam:GetRole",
          "iam:GetRolePolicy",
          "iam:GetPolicy",
          "iam:GetPolicyVersion",
          "iam:ListRolePolicies",
          "iam:ListAttachedRolePolicies"
        ]
        Resource = "*"
      }
    ]
  })
}

module "spacelift_deploy_role" {
  source = "../../modules/iam/role"

  name = local.spacelift_role_name

  # Custom assume role policy for Spacelift with ExternalId condition
  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${local.spacelift_account_id}:root"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringLike = {
            "sts:ExternalId" = "CrisisTextLine@*"
          }
        }
      }
    ]
  })

  # Attach AdministratorAccess if use_admin_policy is true
  policy_arns = var.use_admin_policy ? {
    admin = "arn:aws:iam::aws:policy/AdministratorAccess"
  } : {}

  # Use custom inline policy if not using admin
  inline_policies = var.use_admin_policy ? {} : {
    spacelift-deploy-policy = local.spacelift_custom_policy
  }

  tags = merge(local.common_tags, {
    Name    = local.spacelift_role_name
    Purpose = "spacelift-deployment"
    Access  = "spacelift-only"
  })
}
