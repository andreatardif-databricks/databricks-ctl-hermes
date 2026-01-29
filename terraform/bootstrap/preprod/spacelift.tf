# ==============================================================================
# SPACELIFT DEPLOYMENT ROLE
# ==============================================================================
# This role has full deployment permissions and should only be used by Spacelift
# Role Name: hermes-preprod-spacelift-deploy

resource "aws_iam_role" "spacelift_deploy" {
  name = "${var.project_name}-${var.environment}-spacelift-deploy"

  assume_role_policy = jsonencode({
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

  tags = merge(local.common_tags, {
    Name    = "${var.project_name}-${var.environment}-spacelift-deploy"
    Purpose = "spacelift-deployment"
    Access  = "spacelift-only"
  })
}

# Use admin policy for Spacelift (full deployment permissions)
resource "aws_iam_role_policy_attachment" "spacelift_deploy_admin" {
  count = var.use_admin_policy ? 1 : 0

  role       = aws_iam_role.spacelift_deploy.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

# Custom policy with deployment permissions (alternative to admin)
resource "aws_iam_role_policy" "spacelift_deploy_custom" {
  count = var.use_admin_policy ? 0 : 1

  name = "${var.project_name}-${var.environment}-spacelift-deploy-policy"
  role = aws_iam_role.spacelift_deploy.id

  policy = jsonencode({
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
          "kms:Decrypt",
          "kms:GetKeyPolicy",
          "kms:PutKeyPolicy",
          "kms:ListAliases",
          "kms:EnableKeyRotation",
          "kms:DisableKey",
          "kms:ScheduleKeyDeletion",
          "kms:TagResource",
          "kms:UntagResource",
          "kms:ListKeys",
          "kms:ListResourceTags",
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
          "cloudformation:*"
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
