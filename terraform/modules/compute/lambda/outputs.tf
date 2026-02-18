# ==============================================================================
# COMPUTE MODULE OUTPUTS
# ==============================================================================

output "lambda_function_arn" {
  description = "ARN of the Lambda function"
  value       = aws_lambda_function.this.arn
}

output "lambda_function_name" {
  description = "Name of the Lambda function"
  value       = aws_lambda_function.this.function_name
}

output "lambda_role_arn" {
  description = "ARN of the Lambda execution role"
  value       = aws_iam_role.this.arn
}

output "lambda_role_name" {
  description = "Name of the Lambda execution role"
  value       = aws_iam_role.this.name
}

output "cloudwatch_log_group_name" {
  description = "Name of the CloudWatch log group"
  value       = aws_cloudwatch_log_group.this.name
}

output "lambda_function_url" {
  description = "The URL of the Lambda Function URL (if enabled)"
  value       = var.create_function_url ? aws_lambda_function_url.this[0].function_url : null
}

output "lambda_function_url_id" {
  description = "The unique identifier for the Lambda Function URL"
  value       = var.create_function_url ? aws_lambda_function_url.this[0].url_id : null
}

output "lambda_invoke_arn" {
  description = "Invoke ARN of the Lambda function (for API Gateway integration)"
  value       = aws_lambda_function.this.invoke_arn
}
