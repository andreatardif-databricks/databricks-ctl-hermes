# ==============================================================================
# ALCHEMY FIELD-LEVEL ENCRYPTION KEYS
# ==============================================================================
# AES-256 encryption keys for re-encrypting Chimera PII in Bronze.
# The Bronze pipeline decrypts Chimera envelopes (via KMS) then re-encrypts
# with these Alchemy-owned keys so downstream layers are self-contained.
#
# Key naming includes the environment prefix (ctl-dev-us-east-1) to match
# the existing Secrets Manager IAM policy on uc_service_credential_secrets.
#
# Rotation: generate a new key (column-key-v2), update pipeline config to
# use the new version. Old keys stay — Silver resolves version from the
# v{n}: prefix on each encrypted value.
#
# Generate the key value with: openssl rand -hex 32
# Pass it at apply time: tofu apply -var="alchemy_column_key_v1_hex=<value>"
#
# Related: alchemy/docs/architecture/field-level-encryption.md
# Jira: DATA-1737

variable "alchemy_column_key_v1_hex" {
  description = "Hex-encoded 32-byte AES-256 key for Alchemy field-level encryption. Generate with: openssl rand -hex 32"
  type        = string
  sensitive   = true
}

module "alchemy_column_key_v1" {
  source = "../../../modules/aws-secret-manager"

  # Name includes ctl-dev-us-east-1 to match the existing IAM policy scope
  # on uc_service_credential_secrets (arn:...secret:*ctl-dev-us-east-1*)
  secret_name        = "ctl-dev-us-east-1/ctl-encryption-keys/column-key-v1"
  secret_description = "AES-256-GCM key for Alchemy field-level encryption (version 1)"
  secret_value       = var.alchemy_column_key_v1_hex

  # Don't overwrite the key on subsequent applies — key rotation is manual
  ignore_secret_changes = true

  recovery_window_days = 30
  purpose_tag          = "field-encryption"

  common_tags = merge(var.common_tags, {
    "alchemy:purpose" = "field-encryption"
  })
}
