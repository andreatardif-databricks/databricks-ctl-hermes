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

# Attach AWS managed policy for broader EC2 permissions
resource "aws_iam_role_policy_attachment" "estuary_ec2_full_access" {
  role       = aws_iam_role.estuary_cross_account_vpc_endpoint.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2FullAccess"
}

# ==============================================================================
# WEB IDENTITY FEDERATION ROLE
# ==============================================================================

# IAM role for Estuary Web Identity Federation
resource "aws_iam_role" "estuary_web_identity" {
  name = "estuary-web-identity-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = var.oidc_provider_arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${var.estuary_oidc_condition_key}:aud" = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/estuary-web-identity-role"
          }
          StringLike = {
            "${var.estuary_oidc_condition_key}:sub" = var.estuary_oidc_subject_condition
          }
        }
      }
    ]
  })

  tags = merge(var.common_tags, {
    Name    = "Estuary Web Identity Role"
    Purpose = "estuary-web-identity-federation"
  })
}

# Policy for Estuary Web Identity role
resource "aws_iam_role_policy" "estuary_web_identity" {
  name = "estuary-web-identity-policy"
  role = aws_iam_role.estuary_web_identity.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket"
        ]
        Resource = [
          var.data_bucket_arn,
          "${var.data_bucket_arn}/*"
        ]
      },
      # CloudWatch Logs permissions
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/estuary/*"
      }
    ]
  })
}

# IAM policy for Estuary cross-account access
resource "aws_iam_role_policy" "estuary_cross_account" {
  name = "estuary-cross-account-vpc-endpoint-policy"
  role = aws_iam_role.estuary_cross_account_vpc_endpoint.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      # EC2 actions that don't support resource-level permissions (must be unrestricted)
      {
        Effect = "Allow"
        Action = [
          "ec2:Describe*",
          "ec2:GetConsoleOutput",
          "ec2:GetConsoleScreenshot",
          "ec2:GetPasswordData"
        ]
        Resource = "*"
      },
      # EC2 actions that can be restricted to our VPC
      {
        Effect = "Allow"
        Action = [
          "ec2:RunInstances",
          "ec2:TerminateInstances",
          "ec2:StartInstances",
          "ec2:StopInstances",
          "ec2:RebootInstances",
          "ec2:ModifyInstanceAttribute",
          "ec2:CreateNetworkInterface",
          "ec2:DeleteNetworkInterface",
          "ec2:AttachNetworkInterface",
          "ec2:DetachNetworkInterface",
          "ec2:ModifyNetworkInterfaceAttribute",
          "ec2:CreateTags",
          "ec2:DeleteTags",
          "ec2:CreateSecurityGroup",
          "ec2:DeleteSecurityGroup",
          "ec2:AuthorizeSecurityGroupIngress",
          "ec2:AuthorizeSecurityGroupEgress",
          "ec2:RevokeSecurityGroupIngress",
          "ec2:RevokeSecurityGroupEgress",
          "ec2:ModifySecurityGroupRules"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "ec2:vpc" = var.vpc_arn
          }
        }
      },
      # CloudWatch permissions for monitoring
      {
        Effect = "Allow"
        Action = [
          "cloudwatch:PutMetricData",
          "cloudwatch:GetMetricStatistics",
          "cloudwatch:ListMetrics",
          "cloudwatch:DescribeAlarms"
        ]
        Resource = "*"
      },
      # Auto Scaling permissions
      {
        Effect = "Allow"
        Action = [
          "autoscaling:DescribeAutoScalingGroups",
          "autoscaling:DescribeAutoScalingInstances",
          "autoscaling:DescribeLaunchConfigurations",
          "autoscaling:DescribeScalingActivities",
          "autoscaling:CreateAutoScalingGroup",
          "autoscaling:UpdateAutoScalingGroup",
          "autoscaling:DeleteAutoScalingGroup",
          "autoscaling:CreateLaunchConfiguration",
          "autoscaling:DeleteLaunchConfiguration"
        ]
        Resource = "*"
      },
      # Load Balancer permissions
      {
        Effect = "Allow"
        Action = [
          "elasticloadbalancing:Describe*",
          "elasticloadbalancing:CreateLoadBalancer",
          "elasticloadbalancing:DeleteLoadBalancer",
          "elasticloadbalancing:ModifyLoadBalancerAttributes",
          "elasticloadbalancing:CreateTargetGroup",
          "elasticloadbalancing:DeleteTargetGroup",
          "elasticloadbalancing:RegisterTargets",
          "elasticloadbalancing:DeregisterTargets"
        ]
        Resource = "*"
      },
      # IAM permissions for service-linked roles
      {
        Effect = "Allow"
        Action = [
          "iam:CreateServiceLinkedRole"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "iam:AWSServiceName" = [
              "autoscaling.amazonaws.com",
              "ec2scheduled.amazonaws.com",
              "elasticloadbalancing.amazonaws.com",
              "spot.amazonaws.com",
              "spotfleet.amazonaws.com"
            ]
          }
        }
      },
      # Logging permissions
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
