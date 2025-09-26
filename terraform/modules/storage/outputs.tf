# terraform/accounts/modules/storage/outputs.tf

output "bucket_name" {
  description = "Name of the Estuary data storage bucket"
  value       = aws_s3_bucket.estuary_data_storage.bucket
}

output "bucket_arn" {
  description = "ARN of the Estuary data storage bucket"
  value       = aws_s3_bucket.estuary_data_storage.arn
}

output "bucket_id" {
  description = "ID of the Estuary data storage bucket"
  value       = aws_s3_bucket.estuary_data_storage.id
}

output "bucket_domain_name" {
  description = "Domain name of the Estuary data storage bucket"
  value       = aws_s3_bucket.estuary_data_storage.bucket_domain_name
}
