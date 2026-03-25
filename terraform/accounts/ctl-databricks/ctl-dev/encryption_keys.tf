# ==============================================================================
# ALCHEMY PII RE-ENCRYPTION KEYS
# ==============================================================================
# AES-256 keys used by the Bronze pipeline to re-encrypt Chimera PII.
# Flow: Chimera envelope (KMS) -> decrypt -> re-encrypt with this key -> Bronze
#
# Key naming includes the environment prefix (ctl-dev-us-east-1) to match
# the existing Secrets Manager IAM policy on uc_service_credential_secrets.
#
# Rotation: generate a new key (v2), update pipeline config. Old keys stay —
# Silver resolves version from the v{n}: prefix on each encrypted value.
#
# Same pattern as Chimera's random_password for DB credentials
# (terraform-root-modules/terraform/logicalgroups/chimera/db-password-users.tf)
#
# Related: alchemy/docs/architecture/field-level-encryption.md
# Jira: DATA-1737

# Generate a 32-byte (256-bit) random key for AES-256-GCM encryption.
# Stored in Terraform state — ensure state backend is encrypted at rest.
resource "random_id" "alchemy_pii_reencryption_key_v1" {
  byte_length = 32
}

module "alchemy_pii_reencryption_key_v1" {
  source = "../../../modules/aws-secret-manager"

  # Name includes ctl-dev-us-east-1 to match the existing IAM policy scope
  # on uc_service_credential_secrets (arn:...secret:*ctl-dev-us-east-1*)
  secret_name        = "ctl-dev-us-east-1/alchemy/pii-reencryption-key-v1"
  secret_description = "AES-256-GCM key for re-encrypting Chimera PII in Alchemy Bronze (version 1)"
  secret_value       = random_id.alchemy_pii_reencryption_key_v1.hex

  # Don't overwrite the key on subsequent applies — key rotation is manual
  ignore_secret_changes = true

  recovery_window_days = 30
  purpose_tag          = "pii-reencryption"

  common_tags = merge(var.common_tags, {
    "alchemy:purpose" = "pii-reencryption"
  })
}
