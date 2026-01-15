# ==============================================================================
# IAM ROLE AND POLICIES FOR LAMBDA EXECUTION
# ==============================================================================

# ------------------------------------------------------------------------------
# Lambda Execution Role
# ------------------------------------------------------------------------------
resource "aws_iam_role" "lambda_exec" {
  name = local.lambda_role_name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = local.tags
}

# ------------------------------------------------------------------------------
# Combined IAM Policy
# ------------------------------------------------------------------------------
resource "aws_iam_policy" "lambda_policy" {
  name        = "${local.lambda_role_name}-policy"
  description = "Combined policy for Lambda execution: SSM, Secrets Manager, CloudWatch Logs"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat(
      # SSM Parameter Store Access
      length(local.ssm_parameter_arns) > 0 ? [
        {
          Sid    = "SSMParameterAccess"
          Effect = "Allow"
          Action = [
            "ssm:GetParameter",
            "ssm:GetParameters",
            "ssm:GetParametersByPath"
          ]
          Resource = local.ssm_parameter_arns
        }
      ] : [],

      # Secrets Manager Access
      length(var.secret_manager_arns) > 0 ? [
        {
          Sid      = "SecretsManagerAccess"
          Effect   = "Allow"
          Action   = "secretsmanager:GetSecretValue"
          Resource = var.secret_manager_arns
        }
      ] : [],

      # Lambda Invoke Access (for chaining lambdas)
      length(var.lambda_invoke_arns) > 0 ? [
        {
          Sid      = "LambdaInvokeAccess"
          Effect   = "Allow"
          Action   = "lambda:InvokeFunction"
          Resource = var.lambda_invoke_arns
        }
      ] : [],

      # CloudWatch Logs (always required)
      [
        {
          Sid    = "CloudWatchLogs"
          Effect = "Allow"
          Action = [
            "logs:CreateLogGroup",
            "logs:CreateLogStream",
            "logs:PutLogEvents"
          ]
          Resource = "arn:aws:logs:*:*:*"
        }
      ],

      # Additional custom policy statements
      [
        for statement in var.additional_policy_statements : {
          Sid      = lookup(statement, "Sid", null)
          Effect   = statement.Effect
          Action   = statement.Actions
          Resource = statement.Resources
        }
      ]
    )
  })

  tags = local.tags
}

# ------------------------------------------------------------------------------
# Attach Policy to Role
# ------------------------------------------------------------------------------
resource "aws_iam_role_policy_attachment" "lambda_policy" {
  role       = aws_iam_role.lambda_exec.name
  policy_arn = aws_iam_policy.lambda_policy.arn
}
