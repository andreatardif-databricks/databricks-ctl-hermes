# ==============================================================================
# KMS KEY FOR TERRAFORM STATE ENCRYPTION
# ==============================================================================
# Optional KMS key for S3 bucket encryption. Disabled by default for this
# environment but available if needed.

module "terraform_state_kms" {
  source = "../../modules/kms"
  count  = var.enable_kms_encryption ? 1 : 0

  description             = "KMS key for ${var.project_name} ${var.environment} Terraform state encryption"
  alias_name              = "${var.project_name}-${var.environment}-terraform-state"
  deletion_window_in_days = var.kms_key_deletion_window
  enable_key_rotation     = true
  purpose_tag             = "terraform-state-encryption"
  common_tags             = local.common_tags
}
