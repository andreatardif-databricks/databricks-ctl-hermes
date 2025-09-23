# terraform/accounts/modules/lambda/chimera_db_lambda.tf
#
# Lambda function for cross-account database access

# Lambda execution role
resource "aws_iam_role" "chimera_lambda_execution_role" {
  name = "hermes-chimera-lambda-execution-role"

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

  tags = merge(var.common_tags, {
    Name    = "hermes-chimera-lambda-execution-role"
    Purpose = "lambda-cross-account-db-access"
  })
}

# Policy for Lambda basic execution
resource "aws_iam_policy" "chimera_lambda_basic_policy" {
  name        = "hermes-chimera-lambda-basic-policy"
  description = "Basic execution policy for Chimera database Lambda"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      }
    ]
  })
}

# Policy for cross-account role assumption
resource "aws_iam_policy" "chimera_lambda_cross_account_policy" {
  name        = "hermes-chimera-lambda-cross-account-policy"
  description = "Policy allowing Lambda to assume Chimera cross-account role"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "sts:AssumeRole"
        ]
        Resource = "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.chimera_external_id
          }
        }
      }
    ]
  })
}

# Attach policies to Lambda execution role
resource "aws_iam_role_policy_attachment" "lambda_basic_execution" {
  role       = aws_iam_role.chimera_lambda_execution_role.name
  policy_arn = aws_iam_policy.chimera_lambda_basic_policy.arn
}

resource "aws_iam_role_policy_attachment" "lambda_cross_account" {
  role       = aws_iam_role.chimera_lambda_execution_role.name
  policy_arn = aws_iam_policy.chimera_lambda_cross_account_policy.arn
}

# Package Lambda function code
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = "${path.module}/lambda_code"
  output_path = "${path.module}/lambda_chimera_db.zip"
}

# Lambda function
resource "aws_lambda_function" "chimera_db_function" {
  filename         = data.archive_file.lambda_zip.output_path
  function_name    = "hermes-chimera-db-access"
  role            = aws_iam_role.chimera_lambda_execution_role.arn
  handler         = "lambda_chimera_db.lambda_handler"
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  runtime         = "python3.9"
  timeout         = 300  # 5 minutes
  memory_size     = 512  # 512 MB

  environment {
    variables = {
      CHIMERA_CROSS_ACCOUNT_ROLE_ARN = "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
      CHIMERA_EXTERNAL_ID           = var.chimera_external_id
      CHIMERA_DB_ENDPOINT           = var.chimera_db_endpoint
      CHIMERA_DB_PORT              = "5432"
      CHIMERA_DB_NAME              = "chimera"
      CHIMERA_DB_USER              = var.chimera_db_user
    }
  }

  # VPC configuration (if Lambda needs to be in VPC)
  # vpc_config {
  #   subnet_ids         = var.lambda_subnet_ids
  #   security_group_ids = var.lambda_security_group_ids
  # }

  tags = merge(var.common_tags, {
    Name    = "hermes-chimera-db-access"
    Purpose = "cross-account-database-access"
  })

  depends_on = [
    aws_iam_role_policy_attachment.lambda_basic_execution,
    aws_iam_role_policy_attachment.lambda_cross_account,
  ]
}

# CloudWatch Log Group for Lambda
resource "aws_cloudwatch_log_group" "chimera_lambda_logs" {
  name              = "/aws/lambda/hermes-chimera-db-access"
  retention_in_days = 14

  tags = merge(var.common_tags, {
    Name    = "hermes-chimera-lambda-logs"
    Purpose = "lambda-logging"
  })
}

# Lambda layer for psycopg2 (PostgreSQL driver)
resource "aws_lambda_layer_version" "psycopg2_layer" {
  filename            = "${path.module}/layers/psycopg2-layer.zip"
  layer_name          = "hermes-psycopg2-layer"
  compatible_runtimes = ["python3.9"]
  description         = "PostgreSQL adapter for Python (psycopg2)"

  # You would need to create this layer manually or use a pre-built one
  # Instructions for creating the layer are in the comments below
}

# Attach the psycopg2 layer to the Lambda function
resource "aws_lambda_function" "chimera_db_function_with_layer" {
  filename         = data.archive_file.lambda_zip.output_path
  function_name    = "hermes-chimera-db-access"
  role            = aws_iam_role.chimera_lambda_execution_role.arn
  handler         = "lambda_chimera_db.lambda_handler"
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256
  runtime         = "python3.9"
  timeout         = 300
  memory_size     = 512

  layers = [aws_lambda_layer_version.psycopg2_layer.arn]

  environment {
    variables = {
      CHIMERA_CROSS_ACCOUNT_ROLE_ARN = "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
      CHIMERA_EXTERNAL_ID           = var.chimera_external_id
      CHIMERA_DB_ENDPOINT           = var.chimera_db_endpoint
      CHIMERA_DB_PORT              = "5432"
      CHIMERA_DB_NAME              = "chimera"
      CHIMERA_DB_USER              = var.chimera_db_user
    }
  }

  tags = merge(var.common_tags, {
    Name    = "hermes-chimera-db-access"
    Purpose = "cross-account-database-access"
  })

  depends_on = [
    aws_iam_role_policy_attachment.lambda_basic_execution,
    aws_iam_role_policy_attachment.lambda_cross_account,
    aws_cloudwatch_log_group.chimera_lambda_logs,
  ]
}
