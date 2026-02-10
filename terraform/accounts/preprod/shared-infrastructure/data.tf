# Get current AWS account ID
data "aws_caller_identity" "current" {}

# Secret bootstrapped in terraform/bootstrap/preprod/cloudflare_secrets.tf
data "aws_secretsmanager_secret_version" "cloudflare_api_token" {
  secret_id = "cloudflare/hermes/api-token"
}

locals {
  cloudflare_api_token = jsondecode(
    data.aws_secretsmanager_secret_version.cloudflare_api_token.secret_string
  ).api_token
}
