# ==============================================================================
# AWS LAMBDA API ROUTER MODULE
# ==============================================================================
# Creates a Lambda function with:
# - IAM execution role with SSM, Secrets Manager, and CloudWatch permissions
# - Function URL for public HTTPS endpoint (with custom auth in Lambda code)
# - Support for Lambda layers
#
# Migrated from: wakanda/provisioning/terraform/common/aws-lambda/
# ==============================================================================

# ------------------------------------------------------------------------------
# Package Lambda Source Code
# ------------------------------------------------------------------------------
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = var.lambda_source_dir
  output_path = "${path.module}/.terraform/lambda_${var.lambda_function_name}.zip"
}

# ------------------------------------------------------------------------------
# Lambda Function
# ------------------------------------------------------------------------------
resource "aws_lambda_function" "this" {
  function_name    = local.lambda_function_name
  handler          = var.lambda_handler
  runtime          = var.lambda_runtime
  role             = aws_iam_role.lambda_exec.arn
  filename         = data.archive_file.lambda_zip.output_path
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  timeout          = var.lambda_timeout
  memory_size      = var.lambda_memory_size
  tags             = local.tags

  environment {
    variables = var.lambda_env_variables
  }

  layers = length(var.lambda_layer_arns) > 0 ? var.lambda_layer_arns : null
}

# ------------------------------------------------------------------------------
# Lambda Function URL (Public HTTPS Endpoint)
# ------------------------------------------------------------------------------
resource "aws_lambda_function_url" "this" {
  count              = var.create_function_url ? 1 : 0
  function_name      = aws_lambda_function.this.function_name
  authorization_type = "NONE" # Custom auth implemented in Lambda code

  cors {
    allow_credentials = true
    allow_origins     = var.cors_allow_origins
    allow_methods     = var.cors_allow_methods
    allow_headers     = var.cors_allow_headers
  }

  depends_on = [aws_lambda_function.this]
}

# ------------------------------------------------------------------------------
# Permission for Public Function URL Access
# ------------------------------------------------------------------------------
resource "aws_lambda_permission" "function_url_public_access" {
  count                  = var.create_function_url ? 1 : 0
  statement_id           = "AllowFunctionUrlPublicAccess"
  action                 = "lambda:InvokeFunctionUrl"
  function_name          = aws_lambda_function.this.function_name
  principal              = "*"
  function_url_auth_type = "NONE"
}
