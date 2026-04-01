# ==============================================================================
# SPACELIFT DEPLOYMENT ROLE
# ==============================================================================
# This role has full deployment permissions and should only be used by Spacelift.
# Uses the iam/role module for consistency across bootstraps.
# Role Name: hermes-innovation-sandbox-spacelift-deploy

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
  spacelift_custom_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          # ACM permissions (required for custom domain certificate creation and validation)
          "acm:RequestCertificate",
          "acm:DescribeCertificate",
          "acm:ListCertificates",
          "acm:DeleteCertificate",
          "acm:GetCertificate",
          "acm:ListTagsForCertificate",
          "acm:AddTagsToCertificate",
          "acm:RemoveTagsFromCertificate",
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
          # API Gateway permissions
          "apigateway:*",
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
          # IAM user permissions (for service users)
          "iam:CreateUser",
          "iam:DeleteUser",
          "iam:GetUser",
          "iam:TagUser",
          "iam:UntagUser",
          "iam:ListUserTags",
          "iam:CreateAccessKey",
          "iam:DeleteAccessKey",
          "iam:ListAccessKeys",
          "iam:AttachUserPolicy",
          "iam:DetachUserPolicy",
          "iam:ListAttachedUserPolicies",
          # Instance Profile permissions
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
          # Service-linked roles (auto-created by EKS, RDS, Auto Scaling, ELB on first use in a fresh account)
          "iam:CreateServiceLinkedRole",
          # KMS permissions (for encryption)
          "kms:CreateKey",
          "kms:CreateAlias",
          "kms:DeleteAlias",
          "kms:DescribeKey",
          "kms:Decrypt",
          "kms:GetKeyPolicy",
          "kms:PutKeyPolicy",
          "kms:ListAliases",
          "kms:EnableKeyRotation",
          "kms:GetKeyRotationStatus",
          "kms:DisableKey",
          "kms:ScheduleKeyDeletion",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:ListKeys",
          "kms:ListResourceTags",
          # KMS grants (required when associating a CMK with an EKS cluster for secrets encryption)
          "kms:CreateGrant",
          "kms:ListGrants",
          "kms:RevokeGrant",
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
          # DynamoDB
          "dynamodb:*",
          # Auto Scaling
          "autoscaling:*"
        ]
        Resource = "*"
      },
    ]
  })
}

module "spacelift_role" {
  source = "../../modules/iam/role"

  name                    = local.spacelift_role_name
  assume_role_policy_json = local.spacelift_assume_role_policy
  max_session_duration    = 7200 # 2 hours - long-running operations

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
