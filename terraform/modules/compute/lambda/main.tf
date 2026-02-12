# ==============================================================================
# GENERIC LAMBDA FUNCTION MODULE
# ==============================================================================
# Generic Lambda function module for container-based Lambda deployments
# Supports VPC configuration, cross-account access, and custom IAM policies
# All Lambda-specific configuration must be provided via variables

# Local variables for naming consistency
locals {
  function_name = "${var.project_name}-${var.environment}-${var.function_name}"
}

# IAM role for Lambda execution
resource "aws_iam_role" "this" {
  name = "${local.function_name}-lambda"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = {
        Service = "lambda.amazonaws.com"
      }
    }]
  })

  tags = merge(var.common_tags, {
    Name    = "${local.function_name}-lambda"
    Purpose = "lambda-execution-role"
  })
}

# Attach basic Lambda execution policy
resource "aws_iam_role_policy_attachment" "basic" {
  role       = aws_iam_role.this.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Attach VPC access policy when Lambda is configured to run in a VPC
# This grants permissions to create/delete/describe ENIs for VPC connectivity
resource "aws_iam_role_policy_attachment" "vpc" {
  count      = var.vpc_config != null ? 1 : 0
  role       = aws_iam_role.this.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

# Custom policy for Lambda
resource "aws_iam_role_policy" "custom" {
  name = "${local.function_name}-policy"
  role = aws_iam_role.this.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      [
        {
          Effect = "Allow"
          Action = [
            "logs:CreateLogGroup",
            "logs:CreateLogStream",
            "logs:PutLogEvents"
          ]
          Resource = "arn:aws:logs:${var.aws_region}:*:log-group:/aws/lambda/${local.function_name}:*"
        },
        {
          Effect = "Allow"
          Action = [
            "rds:DescribeDBInstances",
            "rds:DescribeDBClusters"
          ]
          Resource = "*"
        }
      ],
      # Conditionally add cross-account assume role permission
      var.cross_account_role_arn != null ? [
        {
          Effect = "Allow"
          Action = [
            "sts:AssumeRole"
          ]
          Resource = var.cross_account_role_arn
          Condition = {
            StringEquals = {
              "sts:ExternalId" = var.external_id
            }
          }
        }
      ] : [],
      # Add any additional IAM policy statements provided by the caller
      var.additional_iam_policy_statements
    )
  })
}

# Placeholder archive for initial Zip Lambda creation (Zip Lambdas cannot be created empty)
# This minimal handler is immediately replaced by CI/CD (GitHub Actions)
# Only created when package_type = "Zip" and no source_dir provided
# Location: lambdas/lambda_placeholder/ (temporary handler for Terraform provisioning)
data "archive_file" "lambda_placeholder" {
  count       = var.package_type == "Zip" && var.source_dir == null ? 1 : 0
  type        = "zip"
  source_file = "${path.module}/../../../../lambdas/lambda_placeholder/lambda_handler.py"
  output_path = "${path.module}/.terraform/lambda_placeholder_${local.function_name}.zip"
}

# Archive from source directory (legacy support for Lambdas still deployed via Terraform)
# For new CI/CD-managed Lambdas, use placeholder instead (source_dir = null)
data "archive_file" "lambda_source" {
  count       = var.package_type == "Zip" && var.source_dir != null ? 1 : 0
  type        = "zip"
  source_dir  = var.source_dir
  output_path = "${path.module}/.terraform/lambda_${local.function_name}.zip"
}

# Lambda function (supporting both container and zip deployments)
resource "aws_lambda_function" "this" {
  function_name = local.function_name
  role          = aws_iam_role.this.arn

  # Package type and deployment artifact
  package_type = var.package_type

  # Container image configuration (when package_type = "Image")
  image_uri = var.package_type == "Image" ? var.ecr_image_uri : null

  # Zip deployment configuration (when package_type = "Zip")
  # Uses placeholder for CI/CD-managed Lambdas (source_dir = null) or source archive for legacy
  filename = var.package_type == "Zip" ? (
    var.source_dir != null ? data.archive_file.lambda_source[0].output_path : data.archive_file.lambda_placeholder[0].output_path
  ) : null
  source_code_hash = var.package_type == "Zip" ? (
    var.source_dir != null ? data.archive_file.lambda_source[0].output_base64sha256 : data.archive_file.lambda_placeholder[0].output_base64sha256
  ) : null
  handler = var.package_type == "Zip" ? var.handler : null
  runtime = var.package_type == "Zip" ? var.runtime : null

  # Lambda configuration
  timeout     = var.lambda_timeout
  memory_size = var.lambda_memory_size

  # Environment variables
  environment {
    variables = merge(
      {
        ENVIRONMENT = var.environment
        LOG_LEVEL   = var.log_level
      },
      var.lambda_environment_variables
    )
  }

  # VPC configuration (if needed for database access)
  dynamic "vpc_config" {
    for_each = var.vpc_config != null ? [var.vpc_config] : []
    content {
      subnet_ids         = vpc_config.value.subnet_ids
      security_group_ids = vpc_config.value.security_group_ids
    }
  }

  tags = merge(var.common_tags, {
    Name    = local.function_name
    Purpose = var.lambda_purpose
  })

  # Prevent Terraform from updating deployment artifacts after initial deployment
  # This allows CI/CD to deploy new code without Terraform reverting changes
  lifecycle {
    ignore_changes = [
      image_uri,
      filename,
      source_code_hash,
    ]
  }
}

# Lambda Function URL (optional public HTTPS endpoint)
resource "aws_lambda_function_url" "this" {
  count              = var.create_function_url ? 1 : 0
  function_name      = aws_lambda_function.this.function_name
  authorization_type = "NONE" # Custom auth implemented in Lambda code

  dynamic "cors" {
    for_each = var.function_url_cors_config != null ? [var.function_url_cors_config] : []
    content {
      allow_credentials = cors.value.allow_credentials
      allow_origins     = cors.value.allow_origins
      allow_methods     = cors.value.allow_methods
      allow_headers     = cors.value.allow_headers
      max_age           = cors.value.max_age
    }
  }

  depends_on = [aws_lambda_function.this]
}

# Permission for public Function URL access
# Both lambda:InvokeFunctionUrl and lambda:InvokeFunction are required for
# AuthType NONE function URLs. Without both, AWS returns 403 Forbidden.
# See: https://docs.aws.amazon.com/lambda/latest/dg/urls-auth.html#urls-auth-none
resource "aws_lambda_permission" "function_url_public" {
  count                  = var.create_function_url ? 1 : 0
  statement_id           = "AllowFunctionUrlPublicAccess"
  action                 = "lambda:InvokeFunctionUrl"
  function_name          = aws_lambda_function.this.function_name
  principal              = "*"
  function_url_auth_type = "NONE"
}

resource "aws_lambda_permission" "function_url_invoke" {
  count                  = var.create_function_url ? 1 : 0
  statement_id           = "AllowFunctionUrlInvokeFunction"
  action                 = "lambda:InvokeFunction"
  function_name          = aws_lambda_function.this.function_name
  principal              = "*"
  function_url_auth_type = "NONE"
}

# CloudWatch Log Group for Lambda
resource "aws_cloudwatch_log_group" "this" {
  name              = "/aws/lambda/${aws_lambda_function.this.function_name}"
  retention_in_days = var.log_retention_days

  tags = merge(var.common_tags, {
    Name    = "${local.function_name}-logs"
    Purpose = "lambda-logs"
  })
}
