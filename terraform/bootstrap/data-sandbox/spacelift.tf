# ==============================================================================
# SPACELIFT DEPLOYMENT ROLE
# ==============================================================================
# This role has full deployment permissions and should only be used by Spacelift.
# Uses the iam/role module for consistency across bootstraps.
# Role Name: hermes-data-sandbox-spacelift-deploy

locals {
  spacelift_role_name = "${var.project_name}-${var.environment}-spacelift-deploy"

  # Spacelift trust policy with external ID condition
  spacelift_assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::324880187172:root"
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

  # Custom deployment policy (used when use_admin_policy = false)
  # Note: data-sandbox includes EKS and IAM user permissions for service accounts
  spacelift_custom_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          # S3 permissions
          "s3:*",
          # EC2 permissions
          "ec2:*",
          # ECS permissions
          "ecs:*",
          # EKS permissions
          "eks:*",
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
          # IAM Instance Profile permissions
          "iam:CreateInstanceProfile",
          "iam:DeleteInstanceProfile",
          "iam:GetInstanceProfile",
          "iam:AddRoleToInstanceProfile",
          "iam:RemoveRoleFromInstanceProfile",
          "iam:TagInstanceProfile",
          "iam:UntagInstanceProfile",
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
          # IAM User permissions (restricted to service accounts path)
          "iam:CreateUser",
          "iam:DeleteUser",
          "iam:GetUser",
          "iam:ListUsers",
          "iam:TagUser",
          "iam:UntagUser",
          "iam:CreateAccessKey",
          "iam:DeleteAccessKey",
          "iam:ListAccessKeys",
          "iam:AttachUserPolicy",
          "iam:DetachUserPolicy",
          "iam:PutUserPolicy",
          "iam:DeleteUserPolicy",
          "iam:ListUserPolicies",
          "iam:GetUserPolicy",
          # OIDC Provider permissions
          "iam:CreateOpenIDConnectProvider",
          "iam:DeleteOpenIDConnectProvider",
          "iam:GetOpenIDConnectProvider",
          "iam:ListOpenIDConnectProviders",
          "iam:TagOpenIDConnectProvider",
          "iam:UntagOpenIDConnectProvider",
          "iam:UpdateOpenIDConnectProviderThumbprint",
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
          # KMS permissions
          "kms:CreateKey",
          "kms:CreateAlias",
          "kms:DeleteAlias",
          "kms:DescribeKey",
          "kms:GetKeyPolicy",
          "kms:GetKeyRotationStatus",
          "kms:ListAliases",
          "kms:ListKeys",
          "kms:ListResourceTags",
          "kms:PutKeyPolicy",
          "kms:ScheduleKeyDeletion",
          "kms:CancelKeyDeletion",
          "kms:EnableKeyRotation",
          "kms:DisableKeyRotation",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:UpdateAlias",
          "kms:UpdateKeyDescription",
          "kms:Encrypt",
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = "*"
      }
    ]
  })
}

module "spacelift_role" {
  source = "../../modules/iam/role"

  name                    = local.spacelift_role_name
  assume_role_policy_json = local.spacelift_assume_role_policy

  # Use admin policy or custom policy based on variable
  policy_arns = var.use_admin_policy ? {
    admin = "arn:aws:iam::aws:policy/AdministratorAccess"
  } : {}

  inline_policies = var.use_admin_policy ? {} : {
    "${local.spacelift_role_name}-policy" = local.spacelift_custom_policy
  }

  tags = merge(local.common_tags, {
    Name    = local.spacelift_role_name
    Purpose = "spacelift-deployment"
    Access  = "spacelift-only"
  })
}
