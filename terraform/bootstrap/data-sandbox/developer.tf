# ==============================================================================
# DEVELOPER READ-ONLY ROLE
# ==============================================================================
# This role allows developers to run 'tofu plan' locally with real state
# but prevents any modifications to infrastructure

resource "aws_iam_role" "developer_readonly" {
  name = "${var.project_name}-${var.environment}-developer-readonly"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          # Allow any authenticated user in the account to assume this role
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Condition = {
          StringLike = {
            # Restrict to SSO users or specific IAM users/roles
            "aws:PrincipalArn" = [
              "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/aws-reserved/sso.amazonaws.com/*",
              "arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/*"
            ]
          }
        }
      }
    ]
  })

  tags = merge(local.common_tags, {
    Name    = "${var.project_name}-${var.environment}-developer-readonly"
    Purpose = "local-terraform-planning"
    Access  = "developer-readonly"
  })
}

# Policy for read-only Terraform operations
resource "aws_iam_role_policy" "developer_readonly" {
  name = "${var.project_name}-${var.environment}-developer-readonly-policy"
  role = aws_iam_role.developer_readonly.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # Allow reading Terraform state from S3
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion",
          "s3:ListBucket",
          "s3:GetBucketVersioning"
        ]
        Resource = [
          module.terraform_state_bucket.bucket_arn,
          "${module.terraform_state_bucket.bucket_arn}/*"
        ]
      },
      # Allow reading S3 lock files (for state locking)
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject"
        ]
        Resource = [
          "${module.terraform_state_bucket.bucket_arn}/*.tflock"
        ]
      },
      # Allow all read-only AWS operations for planning
      {
        Effect = "Allow"
        Action = [
          # EC2 read operations
          "ec2:Describe*",
          "ec2:Get*",
          "ec2:List*",
          # S3 read operations
          "s3:Get*",
          "s3:List*",
          "s3:Describe*",
          # IAM read operations
          "iam:Get*",
          "iam:List*",
          # RDS read operations
          "rds:Describe*",
          "rds:List*",
          # Logs read operations
          "logs:Describe*",
          "logs:List*",
          "logs:Get*",
          # ELB read operations
          "elasticloadbalancing:Describe*",
          # Route53 read operations
          "route53:Get*",
          "route53:List*",
          # Secrets Manager read operations
          "secretsmanager:Describe*",
          "secretsmanager:List*",
          # SSM read operations
          "ssm:Describe*",
          "ssm:Get*",
          "ssm:List*",
          # STS (for identity verification)
          "sts:GetCallerIdentity"
        ]
        Resource = "*"
      }
    ]
  })
}
