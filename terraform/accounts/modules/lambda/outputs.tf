# terraform/accounts/modules/lambda/outputs.tf

output "lambda_function_arn" {
  description = "ARN of the Chimera database access Lambda function"
  value       = aws_lambda_function.chimera_db_function_with_layer.arn
}

output "lambda_function_name" {
  description = "Name of the Chimera database access Lambda function"
  value       = aws_lambda_function.chimera_db_function_with_layer.function_name
}

output "lambda_execution_role_arn" {
  description = "ARN of the Lambda execution role"
  value       = aws_iam_role.chimera_lambda_execution_role.arn
}

output "lambda_invocation_examples" {
  description = "Example payloads for invoking the Lambda function"
  value = {
    count_all_affiliates = {
      query_type = "count"
    }
    count_by_region = {
      query_type    = "count"
      region_filter = "US-WEST"
    }
    regional_summary = {
      query_type = "regional_summary"
    }
    recent_affiliates = {
      query_type = "recent_affiliates"
    }
  }
}

output "lambda_test_commands" {
  description = "AWS CLI commands to test the Lambda function"
  value = {
    count_affiliates = "aws lambda invoke --function-name ${aws_lambda_function.chimera_db_function_with_layer.function_name} --payload '{\"query_type\":\"count\"}' response.json"
    regional_summary = "aws lambda invoke --function-name ${aws_lambda_function.chimera_db_function_with_layer.function_name} --payload '{\"query_type\":\"regional_summary\"}' response.json"
  }
}
