# ==============================================================================
# SPACELIFT DEPLOYMENT ROLE
# ==============================================================================
# Uses the shared IAM role module to create Spacelift deployment role
# See: terraform/modules/iam/role/
#
# Role Name: hermes-us-staging-spacelift-deploy

locals {
  spacelift_role_name = "${var.project_name}-${var.environment}-spacelift-deploy"

  # Spacelift account ID for assume role trust
  spacelift_account_id = "324880187172"

  # Custom policy for Spacelift deployment (when not using admin)
  spacelift_custom_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          # S3 permissions
          "s3:*",
          # EC2 permissions (needed for VPC, subnets, security groups)
          "ec2:*",
          # ECS permissions
          "ecs:*",
          # ECR permissions
          "ecr:*",
          # Lambda permissions
          "lambda:*",
          # IAM permissions (limited)
          "iam:GetRole",
          "iam:GetRolePolicy",
          "iam:GetPolicy",
          "iam:GetPolicyVersion",
          "iam:ListRolePolicies",
          "iam:ListAttachedRolePolicies",
          "iam:ListInstanceProfiles",
          "iam:PassRole",
          "iam:CreateRole",
          "iam:DeleteRole",
          "iam:AttachRolePolicy",
          "iam:DetachRolePolicy",
          "iam:PutRolePolicy",
          "iam:DeleteRolePolicy",
          "iam:TagRole",
          "iam:UntagRole",
          "iam:UpdateAssumeRolePolicy",
          # Additional IAM permissions for policies
          "iam:CreatePolicy",
          "iam:DeletePolicy",
          "iam:CreatePolicyVersion",
          "iam:DeletePolicyVersion",
          "iam:ListPolicyVersions",
          "iam:SetDefaultPolicyVersion",
          "iam:TagPolicy",
          "iam:UntagPolicy",
          "iam:ListInstanceProfilesForRole",
          # Instance Profile permissions (required for Databricks clusters)
          "iam:CreateInstanceProfile",
          "iam:DeleteInstanceProfile",
          "iam:AddRoleToInstanceProfile",
          "iam:RemoveRoleFromInstanceProfile",
          "iam:GetInstanceProfile",
          "iam:TagInstanceProfile",
          "iam:UntagInstanceProfile",
          # OIDC Provider permissions
          "iam:CreateOpenIDConnectProvider",
          "iam:DeleteOpenIDConnectProvider",
          "iam:GetOpenIDConnectProvider",
          "iam:ListOpenIDConnectProviders",
          "iam:TagOpenIDConnectProvider",
          "iam:UntagOpenIDConnectProvider",
          "iam:UpdateOpenIDConnectProviderThumbprint",
          # KMS permissions (for encryption)
          "kms:CreateKey",
          "kms:CreateAlias",
          "kms:DeleteAlias",
          "kms:DescribeKey",
          "kms:GetKeyPolicy",
          "kms:PutKeyPolicy",
          "kms:ListAliases",
          "kms:EnableKeyRotation",
          "kms:GetKeyRotationStatus",
          "kms:DisableKey",
          "kms:ScheduleKeyDeletion",
          "kms:UpdateKeyDescription",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:ListKeys",
          "kms:ListResourceTags",
          # KMS cryptographic operations (needed for Secrets Manager with CMK)
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:GenerateDataKey",
          "kms:GenerateDataKey*",
          # CloudWatch Logs
          "logs:*",
          # Application Load Balancer
          "elasticloadbalancing:*",
          # Route53
          "route53:*",
          # RDS
          "rds:*",
          # Secrets Manager
          "secretsmanager:*",
          # Systems Manager
          "ssm:*",
          # CloudFormation
          "cloudformation:*",
          # STS permissions (for cross-account operations and VPC endpoints)
          "sts:GetCallerIdentity",
          "sts:AssumeRole",
          "sts:GetSessionToken"
        ]
        Resource = "*"
      },
      {
        # Deny dangerous IAM actions
        Effect = "Deny"
        Action = [
          "iam:CreateUser",
          "iam:DeleteUser",
          "iam:CreateAccessKey",
          "iam:DeleteAccessKey",
          "iam:PutUserPolicy",
          "iam:AttachUserPolicy"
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
