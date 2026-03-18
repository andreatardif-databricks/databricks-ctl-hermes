output "user_name" {
  description = "The IAM user name"
  value       = aws_iam_user.this.name
}

output "user_arn" {
  description = "The ARN of the IAM user"
  value       = aws_iam_user.this.arn
}

output "user_unique_id" {
  description = "The unique ID assigned by AWS"
  value       = aws_iam_user.this.unique_id
}

output "access_key_id_secret_arn" {
  description = "ARN of the Secrets Manager secret containing the access key ID"
  value       = module.access_key_id_secret.secret_arn
}

output "secret_access_key_secret_arn" {
  description = "ARN of the Secrets Manager secret containing the secret access key"
  value       = module.secret_access_key_secret.secret_arn
}

output "access_key_id_secret_name" {
  description = "Name of the Secrets Manager secret containing the access key ID"
  value       = module.access_key_id_secret.secret_name
}

output "secret_access_key_secret_name" {
  description = "Name of the Secrets Manager secret containing the secret access key"
  value       = module.secret_access_key_secret.secret_name
}
