output "user_name" {
  description = "The IAM user name (created or existing)"
  value       = local.user_name
}

output "user_arn" {
  description = "The ARN of the IAM user (null when create_user is false)"
  value       = var.create_user ? aws_iam_user.this[0].arn : null
}

output "user_unique_id" {
  description = "The unique ID assigned by AWS (null when create_user is false)"
  value       = var.create_user ? aws_iam_user.this[0].unique_id : null
}

output "access_key_id_secret_arn" {
  description = "ARN of the Secrets Manager secret containing the access key ID (null when create_access_key is false)"
  value       = var.create_access_key ? module.access_key_id_secret[0].secret_arn : null
}

output "secret_access_key_secret_arn" {
  description = "ARN of the Secrets Manager secret containing the secret access key (null when create_access_key is false)"
  value       = var.create_access_key ? module.secret_access_key_secret[0].secret_arn : null
}

output "access_key_id_secret_name" {
  description = "Name of the Secrets Manager secret containing the access key ID (null when create_access_key is false)"
  value       = var.create_access_key ? module.access_key_id_secret[0].secret_name : null
}

output "secret_access_key_secret_name" {
  description = "Name of the Secrets Manager secret containing the secret access key (null when create_access_key is false)"
  value       = var.create_access_key ? module.secret_access_key_secret[0].secret_name : null
}
