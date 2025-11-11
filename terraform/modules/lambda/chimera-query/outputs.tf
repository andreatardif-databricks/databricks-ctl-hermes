# terraform/modules/lambda/chimera-query/outputs.tf

output "lambda_function_arn" {
  description = "ARN of the Lambda function"
  value       = aws_lambda_function.chimera_query.arn
}

output "lambda_function_name" {
  description = "Name of the Lambda function"
  value       = aws_lambda_function.chimera_query.function_name
}

output "lambda_role_arn" {
  description = "ARN of the Lambda execution role"
  value       = aws_iam_role.lambda.arn
}

output "lambda_security_group_id" {
  description = "ID of the Lambda security group (if created)"
  value       = length(aws_security_group.lambda) > 0 ? aws_security_group.lambda[0].id : null
}

output "log_group_name" {
  description = "Name of the CloudWatch Log Group"
  value       = aws_cloudwatch_log_group.lambda.name
}

output "invoke_command" {
  description = "AWS CLI command to invoke the Lambda function"
  value       = "aws lambda invoke --function-name ${aws_lambda_function.chimera_query.function_name} --region ${data.aws_region.current.name} --log-type Tail response.json && cat response.json"
}
