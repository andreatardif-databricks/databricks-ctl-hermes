# terraform/bootstrap/main.tf

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
  # No backend block - uses local state for bootstrap
}

provider "aws" {
  profile = var.aws_profile
  region  = var.aws_region
}

# Get current AWS account and caller identity
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
  region     = data.aws_region.current.name
  
  common_tags = merge(var.common_tags, {
    Environment = var.environment
    Project     = var.project_name
    ManagedBy   = "terraform"
    Module      = "bootstrap"
  })
}

# S3 bucket for Terraform state
resource "aws_s3_bucket" "terraform_state" {
  bucket = var.s3_bucket_name != null ? var.s3_bucket_name : "${var.project_name}-${var.environment}-terraform-state"

  tags = merge(local.common_tags, {
    Name    = "Terraform State Bucket"
    Purpose = "terraform-backend"
  })
}

resource "aws_s3_bucket_versioning" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id
  versioning_configuration {
    status = var.enable_s3_versioning ? "Enabled" : "Disabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = var.enable_kms_encryption ? "aws:kms" : "AES256"
      kms_master_key_id = var.enable_kms_encryption ? aws_kms_key.terraform_state[0].arn : null
    }
    bucket_key_enabled = var.enable_kms_encryption
  }
}

resource "aws_s3_bucket_public_access_block" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 Lifecycle configuration
resource "aws_s3_bucket_lifecycle_configuration" "terraform_state" {
  count  = length(var.s3_lifecycle_rules) > 0 ? 1 : 0
  bucket = aws_s3_bucket.terraform_state.id

  dynamic "rule" {
    for_each = var.s3_lifecycle_rules
    content {
      id     = rule.value.id
      status = rule.value.enabled ? "Enabled" : "Disabled"

      filter {}

      noncurrent_version_expiration {
        noncurrent_days = rule.value.noncurrent_version_expiration_days
      }

      abort_incomplete_multipart_upload {
        days_after_initiation = rule.value.abort_incomplete_multipart_upload_days
      }
    }
  }
}

# KMS key for S3 encryption (optional)
resource "aws_kms_key" "terraform_state" {
  count = var.enable_kms_encryption ? 1 : 0

  description             = "KMS key for ${var.project_name} ${var.environment} Terraform state encryption"
  deletion_window_in_days = var.kms_key_deletion_window

  tags = merge(local.common_tags, {
    Name    = "${var.project_name}-${var.environment}-terraform-state-key"
    Purpose = "terraform-state-encryption"
  })
}

resource "aws_kms_alias" "terraform_state" {
  count = var.enable_kms_encryption ? 1 : 0

  name          = "alias/${var.project_name}-${var.environment}-terraform-state"
  target_key_id = aws_kms_key.terraform_state[0].key_id
}

# DynamoDB table for state locking
resource "aws_dynamodb_table" "terraform_locks" {
  name           = var.dynamodb_table_name != null ? var.dynamodb_table_name : "${var.project_name}-${var.environment}-terraform-locks"
  billing_mode   = var.dynamodb_billing_mode
  hash_key       = "LockID"
  
  # Only set capacity if using PROVISIONED billing
  read_capacity  = var.dynamodb_billing_mode == "PROVISIONED" ? var.dynamodb_read_capacity : null
  write_capacity = var.dynamodb_billing_mode == "PROVISIONED" ? var.dynamodb_write_capacity : null

  attribute {
    name = "LockID"
    type = "S"
  }

  point_in_time_recovery {
    enabled = var.enable_point_in_time_recovery
  }

  tags = merge(local.common_tags, {
    Name    = "Terraform Lock Table"
    Purpose = "terraform-backend"
  })
}

# OIDC provider for GitHub Actions
resource "aws_iam_openid_connect_provider" "github" {
  count = var.create_github_oidc_provider ? 1 : 0
  
  url = "https://token.actions.githubusercontent.com"
  
  client_id_list = [
    "sts.amazonaws.com"
  ]
  
  # These are GitHub's SSL certificate fingerprints
  # AWS uses these to verify tokens really came from GitHub
  thumbprint_list = [
    "6938fd4d98bab03faadb97b34396831e3780aea1",
    "1c58a3a8518e8759bf075b76b750d4f2df264fcd"
  ]

  tags = merge(local.common_tags, {
    Name    = "${var.project_name}-${var.environment}-github-oidc"
    Purpose = "github-actions-auth"
  })
}

# IAM role for Terraform deployments (used by both local and GHA)
resource "aws_iam_role" "terraform_deploy" {
  name = "${var.project_name}-${var.environment}-terraform-deploy"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        # Allow your current user/role to assume this role
        {
          Action = "sts:AssumeRole"
          Effect = "Allow"
          Principal = {
            AWS = data.aws_caller_identity.current.arn
          }
        }
      ],
      var.create_github_oidc_provider && var.github_repo != null ? [
        # Allow GitHub Actions to assume this role
        {
          Action = "sts:AssumeRoleWithWebIdentity"
          Effect = "Allow"
          Principal = {
            Federated = aws_iam_openid_connect_provider.github[0].arn
          }
          Condition = {
            StringEquals = {
              "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
            }
            StringLike = {
              "token.actions.githubusercontent.com:sub" = "repo:${var.github_repo}:*"
            }
          }
        }
      ] : []
    )
  })

  tags = merge(local.common_tags, {
    Name    = "${var.project_name}-${var.environment}-terraform-deploy"
    Purpose = "terraform-deployment"
  })
}

# Attach broad permissions for infrastructure deployment
resource "aws_iam_role_policy_attachment" "terraform_deploy_admin" {
  count = var.use_admin_policy ? 1 : 0
  
  role       = aws_iam_role.terraform_deploy.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

# Custom policy with more restrictive permissions (alternative to admin)
resource "aws_iam_role_policy" "terraform_deploy_custom" {
  count = var.use_admin_policy ? 0 : 1
  
  name = "${var.project_name}-${var.environment}-terraform-deploy-policy"
  role = aws_iam_role.terraform_deploy.id
  
  policy = jsonencode({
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
          # DynamoDB permissions
          "dynamodb:GetItem",
          "dynamodb:PutItem",
          "dynamodb:DeleteItem",
          "dynamodb:DescribeTable",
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
          # CloudFormation (for some AWS resources)
          "cloudformation:*"
        ]
        Resource = "*"
      },
      # DynamoDB permissions for the lock table
      {
        Effect = "Allow"
        Action = [
          "dynamodb:GetItem",
          "dynamodb:PutItem", 
          "dynamodb:DeleteItem"
        ]
        Resource = "arn:aws:dynamodb:*:*:table/*-terraform-locks"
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