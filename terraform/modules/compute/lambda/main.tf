# ==============================================================================
# LAMBDA FUNCTION - Chimera CDC Reader
# ==============================================================================
# This Lambda function reads CDC (Change Data Capture) events from Chimera

# IAM role for Lambda execution
resource "aws_iam_role" "chimera_cdc_reader" {
  name = "${var.project_name}-${var.environment}-chimera-cdc-reader-lambda"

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
    Name    = "${var.project_name}-${var.environment}-chimera-cdc-reader-lambda"
    Purpose = "lambda-execution-role"
  })
}

# Attach basic Lambda execution policy
resource "aws_iam_role_policy_attachment" "chimera_cdc_reader_basic" {
  role       = aws_iam_role.chimera_cdc_reader.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole"
}

# Custom policy for Lambda (placeholder - add specific permissions as needed)
resource "aws_iam_role_policy" "chimera_cdc_reader_custom" {
  name = "${var.project_name}-${var.environment}-chimera-cdc-reader-policy"
  role = aws_iam_role.chimera_cdc_reader.id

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
        Resource = "arn:aws:logs:${var.aws_region}:*:log-group:/aws/lambda/${var.project_name}-${var.environment}-chimera-cdc-reader:*"
      },
      {
        Effect = "Allow"
        Action = [
          "sts:AssumeRole"
        ]
        Resource = "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = "hermes-sandbox-chimera-access"
          }
        }
      },
      {
        Effect = "Allow"
        Action = [
          "rds:DescribeDBInstances",
          "rds:DescribeDBClusters"
        ]
        Resource = "*"
      }
    ]
  })
}

# Lambda function (using container image from ECR)
resource "aws_lambda_function" "chimera_cdc_reader" {
  function_name = "${var.project_name}-${var.environment}-chimera-cdc-reader"
  role          = aws_iam_role.chimera_cdc_reader.arn
  
  # Container image configuration
  package_type = "Image"
  image_uri    = var.ecr_image_uri
  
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
    Name    = "${var.project_name}-${var.environment}-chimera-cdc-reader"
    Purpose = "chimera-cdc-processing"
  })

  # Prevent deployment until image is pushed to ECR
  lifecycle {
    ignore_changes = [image_uri]
  }
}

# CloudWatch Log Group for Lambda
resource "aws_cloudwatch_log_group" "chimera_cdc_reader" {
  name              = "/aws/lambda/${aws_lambda_function.chimera_cdc_reader.function_name}"
  retention_in_days = var.log_retention_days

  tags = merge(var.common_tags, {
    Name    = "${var.project_name}-${var.environment}-chimera-cdc-reader-logs"
    Purpose = "lambda-logs"
  })
}
