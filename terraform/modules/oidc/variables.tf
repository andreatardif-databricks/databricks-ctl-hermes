# terraform/accounts/modules/oidc/variables.tf

variable "estuary_oidc_issuer_url" {
  description = "Estuary OIDC issuer URL for web identity federation"
  type        = string
}

variable "estuary_oidc_thumbprints" {
  description = "Thumbprints for the Estuary OIDC provider"
  type        = list(string)
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {}
}
