# ==============================================================================
# LAMBDA API ROUTER MODULE - OUTPUTS
# ==============================================================================

output "lambda_function_name" {
  description = "The name of the Lambda function"
  value       = aws_lambda_function.this.function_name
}

output "lambda_arn" {
  description = "The ARN of the Lambda function"
  value       = aws_lambda_function.this.arn
}

output "lambda_invoke_arn" {
  description = "The ARN to be used for invoking the Lambda function"
  value       = aws_lambda_function.this.invoke_arn
}

output "lambda_role_arn" {
  description = "The ARN of the IAM role associated with the Lambda function"
  value       = aws_iam_role.lambda_exec.arn
}

output "lambda_role_name" {
  description = "The name of the IAM role associated with the Lambda function"
  value       = aws_iam_role.lambda_exec.name
}

output "lambda_function_url" {
  description = "The URL of the Lambda function (if Function URL is enabled)"
  value       = var.create_function_url ? aws_lambda_function_url.this[0].function_url : null
}

output "lambda_function_url_id" {
  description = "The unique identifier for the Lambda Function URL"
  value       = var.create_function_url ? aws_lambda_function_url.this[0].url_id : null
}
