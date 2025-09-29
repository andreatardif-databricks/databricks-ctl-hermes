# terraform/accounts/modules/iam/chimera_cross_account_db.tf
#
# Cross-account database access for Chimera PostgreSQL database
# This allows data-sandbox applications to access chimera-dev database

# Get current AWS account ID
data "aws_caller_identity" "current" {}

# IAM role that applications in data-sandbox can assume to access chimera database
resource "aws_iam_role" "chimera_db_access" {
  name = "hermes-data-sandbox-chimera-db-access"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          # Allow EC2 instances, ECS tasks, etc. in this account
          Service = [
            "ec2.amazonaws.com",
            "ecs-tasks.amazonaws.com"
          ]
        }
        Action = "sts:AssumeRole"
      },
      {
        Effect = "Allow"
        Principal = {
          # Allow IAM users/roles in this account to assume this role
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name        = "hermes-data-sandbox-chimera-db-access"
    Environment = "data-sandbox"
    Purpose     = "cross-account-database-access"
    Project     = "hermes"
  })
}

# Policy that allows assuming the chimera cross-account role
resource "aws_iam_policy" "chimera_db_access_policy" {
  name        = "hermes-data-sandbox-chimera-db-access-policy"
  description = "Policy allowing access to chimera database via cross-account role"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "sts:AssumeRole"
        ]
        Resource = var.chimera_account_id != "" ? [
          "arn:aws:iam::${var.chimera_account_id}:role/chimera-${var.chimera_environment}-cross-account-db-chimera_data_eng_ro"
        ] : []
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.chimera_external_id
          }
        }
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name        = "hermes-data-sandbox-chimera-db-access-policy"
    Environment = "data-sandbox"
    Purpose     = "cross-account-database-access"
    Project     = "hermes"
  })
}

# Attach the policy to the role
resource "aws_iam_role_policy_attachment" "chimera_db_access" {
  role       = aws_iam_role.chimera_db_access.name
  policy_arn = aws_iam_policy.chimera_db_access_policy.arn
}
