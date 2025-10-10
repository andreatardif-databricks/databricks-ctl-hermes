# terraform/accounts/modules/oidc/outputs.tf

output "provider_arn" {
  description = "ARN of the Estuary OIDC provider"
  value       = aws_iam_openid_connect_provider.estuary.arn
}

output "provider_url" {
  description = "URL of the Estuary OIDC provider"
  value       = aws_iam_openid_connect_provider.estuary.url
}

output "provider_client_id_list" {
  description = "Client ID list of the Estuary OIDC provider"
  value       = aws_iam_openid_connect_provider.estuary.client_id_list
}
