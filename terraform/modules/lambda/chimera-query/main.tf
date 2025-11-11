# terraform/modules/lambda/chimera-query/main.tf
# Lambda function to query Chimera database and log results

# ==============================================================================
# DATA SOURCES
# ==============================================================================

data "aws_region" "current" {}
data "aws_caller_identity" "current" {}

# ==============================================================================
# LAMBDA SECURITY GROUP
# ==============================================================================

resource "aws_security_group" "lambda" {
  count       = length(var.security_group_ids) == 0 ? 1 : 0
  name        = "${var.function_name}-lambda-sg"
  description = "Security group for ${var.function_name} Lambda function"
  vpc_id      = var.vpc_id

  # Outbound to Chimera database
  egress {
    description = "Allow outbound to Chimera database"
    from_port   = var.db_port
    to_port     = var.db_port
    protocol    = "tcp"
    cidr_blocks = ["10.23.0.0/16"] # Chimera VPC CIDR
  }

  # Outbound HTTPS for AWS API calls
  egress {
    description = "Allow HTTPS for AWS API calls"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(var.common_tags, {
    Name = "${var.function_name}-lambda-sg"
  })
}

# ==============================================================================
# IAM ROLE AND POLICIES
# ==============================================================================

# Lambda execution role
resource "aws_iam_role" "lambda" {
  name = "${var.function_name}-lambda-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = var.common_tags
}

# Attach AWS managed policy for VPC execution
resource "aws_iam_role_policy_attachment" "lambda_vpc_execution" {
  role       = aws_iam_role.lambda.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

# Custom inline policy for cross-account access and RDS
resource "aws_iam_role_policy" "lambda_chimera_access" {
  name = "${var.function_name}-chimera-access"
  role = aws_iam_role.lambda.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AssumeChimeraCrossAccountRole"
        Effect = "Allow"
        Action = ["sts:AssumeRole"]
        Resource = [var.cross_account_role_arn]
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.external_id
          }
        }
      },
      {
        Sid    = "CloudWatchLogs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = [
          "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${var.function_name}",
          "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${var.function_name}:*"
        ]
      }
    ]
  })
}

# ==============================================================================
# CLOUDWATCH LOG GROUP
# ==============================================================================

resource "aws_cloudwatch_log_group" "lambda" {
  name              = "/aws/lambda/${var.function_name}"
  retention_in_days = var.log_retention_days

  tags = var.common_tags
}

# ==============================================================================
# LAMBDA FUNCTION
# ==============================================================================

# Use pre-built deployment package (created by lambda/build.sh)
# This package includes psycopg2-binary compiled for Lambda runtime
locals {
  deployment_package = "${path.module}/lambda/build/lambda_function.zip"
}

resource "aws_lambda_function" "chimera_query" {
  filename         = local.deployment_package
  function_name    = var.function_name
  role             = aws_iam_role.lambda.arn
  handler          = "chimera_query.lambda_handler"
  source_code_hash = filebase64sha256(local.deployment_package)
  runtime          = var.runtime
  timeout          = var.timeout
  memory_size      = var.memory_size

  # VPC Configuration
  vpc_config {
    subnet_ids = var.subnet_ids
    security_group_ids = length(var.security_group_ids) > 0 ? var.security_group_ids : [
      aws_security_group.lambda[0].id
    ]
  }

  # Environment variables
  environment {
    variables = {
      DB_HOST                = var.db_host
      DB_PORT                = tostring(var.db_port)
      DB_NAME                = var.db_name
      DB_USER                = var.db_user
      CROSS_ACCOUNT_ROLE_ARN = var.cross_account_role_arn
      EXTERNAL_ID            = var.external_id
      AWS_REGION             = data.aws_region.current.name
    }
  }

  # Ensure log group is created first
  depends_on = [
    aws_cloudwatch_log_group.lambda,
    aws_iam_role_policy_attachment.lambda_vpc_execution,
    aws_iam_role_policy.lambda_chimera_access
  ]

  tags = merge(var.common_tags, {
    Name = var.function_name
  })
}
