# terraform/accounts/modules/oidc/main.tf
# OIDC Identity Provider module for Estuary web identity federation

# OIDC Identity Provider for Estuary IAM Auth
resource "aws_iam_openid_connect_provider" "estuary" {
  url = var.estuary_oidc_issuer_url

  client_id_list = [
    "sts.amazonaws.com"
  ]

  # Thumbprints for the OIDC provider
  # These may need to be updated - check with Estuary support if auth fails
  thumbprint_list = var.estuary_oidc_thumbprints

  tags = merge(var.common_tags, {
    Name    = "Estuary OIDC Provider"
    Purpose = "estuary-web-identity-federation"
  })
}
