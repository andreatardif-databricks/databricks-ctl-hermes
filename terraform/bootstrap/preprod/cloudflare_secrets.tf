module "cloudflare_api_token" {
  source = "../../modules/aws-secret-manager"

  secret_name           = "cloudflare/hermes/api-token"
  secret_description    = "Cloudflare API token for DNS management"
  secret_value          = jsonencode({ api_token = "PLACEHOLDER" })
  ignore_secret_changes = true
  purpose_tag           = "cloudflare-dns-management"
  common_tags           = local.common_tags
}
