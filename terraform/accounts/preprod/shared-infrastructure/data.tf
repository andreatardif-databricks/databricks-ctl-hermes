data "aws_secretsmanager_secret_version" "cloudflare_api_token" {
  secret_id = "cloudflare/api-token"
}

locals {
  cloudflare_api_token = jsondecode(
    data.aws_secretsmanager_secret_version.cloudflare_api_token.secret_string
  ).api_token
}
