# Data sources for current AWS context
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

# IAM role for Estuary cross-account VPC endpoint access
resource "aws_iam_role" "estuary_cross_account_vpc_endpoint" {
  name = "estuary-cross-account-vpc-endpoint-access"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${var.estuary_account_id}:root"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.estuary_external_id
          }
        }
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name = "estuary-cross-account-vpc-endpoint-access"
    Purpose = "Allow Estuary to assume this role for VPC endpoint access"
  })
}

# IAM policy for Estuary cross-account access
resource "aws_iam_role_policy" "estuary_cross_account" {
  name = "estuary-cross-account-vpc-endpoint-policy"
  role = aws_iam_role.estuary_cross_account_vpc_endpoint.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DeleteNetworkInterface",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DescribeVpcs",
          "ec2:DescribeSubnets",
          "ec2:DescribeSecurityGroups",
          "ec2:AttachNetworkInterface",
          "ec2:DetachNetworkInterface",
          "ec2:ModifyNetworkInterfaceAttribute",
          "ec2:CreateTags",
          "ec2:DescribeTags",
          "ec2:FullAccess"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "ec2:vpc" = var.vpc_arn
          }
        }
      },
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents",
          "logs:DescribeLogGroups",
          "logs:DescribeLogStreams"
        ]
        Resource = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/estuary-*"
      }
    ]
  })
}
