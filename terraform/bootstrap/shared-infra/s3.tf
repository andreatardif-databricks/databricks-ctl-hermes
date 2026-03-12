# ==============================================================================
# S3 BUCKET FOR TERRAFORM STATE
# ==============================================================================
# Bucket: hermes-shared-infra-terraform-state
#
# This bucket stores state for:
# - terraform/datadog/ (Datadog indexes and RBAC)
# - terraform/spacelift/shared-infra/* (Spacelift stack configs)
# - bootstrap/shared-infra/ (this bootstrap, after migration)
# - bootstrap/<environment>/ (cross-account bootstrap state for other accounts)
# - Any future shared-infra terraform

locals {
  # Cross-account GHA roles that need access to their bootstrap and spacelift state
  # Each account's GHA role can only access bootstrap/<environment>/* and spacelift/<environment>/* prefixes
  cross_account_bootstrap_access = [
    {
      account_id  = "092841053073" # us-staging
      environment = "us-staging"
      role_name   = "hermes-us-east-1-github-actions"
    },
    {
      account_id  = "851725615284" # data-sandbox
      environment = "data-sandbox"
      role_name   = "hermes-data-sandbox-github-actions"
    },
    {
      account_id  = "347084598518" # ca-primary
      environment = "ca-primary"
      role_name   = "hermes-ca-central-1-github-actions"
    },
    {
      account_id  = "533267194638" # preprod
      environment = "preprod"
      role_name   = "hermes-us-east-1-github-actions"
    },
    {
      account_id  = "135624721198" # ctl-databricks
      environment = "ctl-databricks"
      role_name   = "hermes-us-east-1-github-actions"
    },
    {
      account_id  = "115258851062" # uk-primary
      environment = "uk-primary"
      role_name   = "hermes-eu-west-2-github-actions"
    },
    {
      account_id  = "471112657116" # prod
      environment = "prod"
      role_name   = "hermes-us-east-1-github-actions"
    },
    {
      account_id  = "703136292488" # us-primary
      environment = "us-primary"
      role_name   = "hermes-us-east-1-github-actions"
    },
    {
      account_id  = "195029114625" # innovation-sandbox
      environment = "innovation-sandbox"
      role_name   = "hermes-us-east-1-github-actions"
    }
  ]

  bucket_name = "${var.project_name}-${var.environment}-terraform-state"

  # Build the bucket policy for cross-account bootstrap access
  bucket_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Allow cross-account GHA roles to list the bucket with prefix restriction
      {
        Sid    = "AllowCrossAccountListBucket"
        Effect = "Allow"
        Principal = {
          AWS = [for access in local.cross_account_bootstrap_access :
            "arn:aws:iam::${access.account_id}:role/${access.role_name}"
          ]
        }
        Action   = "s3:ListBucket"
        Resource = "arn:aws:s3:::${local.bucket_name}"
        Condition = {
          StringLike = {
            "s3:prefix" = flatten([
              [for access in local.cross_account_bootstrap_access :
                "bootstrap/${access.environment}/*"
              ],
              [for access in local.cross_account_bootstrap_access :
                "spacelift/${access.environment}/*"
              ]
            ])
          }
        }
      },
      # Allow cross-account GHA roles to get bucket location (no condition needed)
      {
        Sid    = "AllowCrossAccountGetBucketLocation"
        Effect = "Allow"
        Principal = {
          AWS = [for access in local.cross_account_bootstrap_access :
            "arn:aws:iam::${access.account_id}:role/${access.role_name}"
          ]
        }
        Action   = "s3:GetBucketLocation"
        Resource = "arn:aws:s3:::${local.bucket_name}"
      },
      # Allow each cross-account GHA role to access their bootstrap and spacelift prefixes
      {
        Sid    = "AllowCrossAccountStateAccess"
        Effect = "Allow"
        Principal = {
          AWS = [for access in local.cross_account_bootstrap_access :
            "arn:aws:iam::${access.account_id}:role/${access.role_name}"
          ]
        }
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject"
        ]
        Resource = flatten([
          [for access in local.cross_account_bootstrap_access :
            "arn:aws:s3:::${local.bucket_name}/bootstrap/${access.environment}/*"
          ],
          [for access in local.cross_account_bootstrap_access :
            "arn:aws:s3:::${local.bucket_name}/spacelift/${access.environment}/*"
          ]
        ])
      }
    ]
  })
}

module "terraform_state_bucket" {
  source = "../../modules/storage"

  bucket_name       = local.bucket_name
  enable_versioning = true
  sse_algorithm     = "AES256"
  bucket_policy     = local.bucket_policy

  lifecycle_rules = [
    {
      id      = "cleanup_old_state_versions"
      enabled = true
      noncurrent_version_expiration = {
        noncurrent_days = 90
      }
    }
  ]

  common_tags = local.common_tags
  bucket_tags = {
    Name    = "Terraform State Bucket"
    Purpose = "terraform-backend"
  }
}
