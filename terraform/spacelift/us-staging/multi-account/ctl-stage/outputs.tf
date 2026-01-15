# terraform/spacelift/us-staging/ctl-stage/outputs.tf

output "stack_id" {
  description = "ID of the Spacelift stack"
  value       = spacelift_stack.ctl_stage.id
}

output "stack_name" {
  description = "Name of the Spacelift stack"
  value       = spacelift_stack.ctl_stage.name
}

output "us_staging_aws_integration_id" {
  description = "ID of the us-staging AWS integration"
  value       = var.create_aws_integration ? spacelift_aws_integration.us_staging[0].id : null
}

output "ctl_databricks_aws_integration_id" {
  description = "ID of the ctl-databricks AWS integration"
  value       = var.create_ctl_databricks_integration ? spacelift_aws_integration.ctl_databricks[0].id : null
}
