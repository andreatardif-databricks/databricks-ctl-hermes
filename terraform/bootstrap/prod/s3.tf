# ==============================================================================
# S3 BUCKET FOR TERRAFORM STATE
# ==============================================================================
# Uses the storage module for consistency across bootstraps.

module "terraform_state_bucket" {
  source = "../../modules/storage"

  bucket_name       = var.s3_bucket_name != null ? var.s3_bucket_name : "${var.project_name}-${var.environment}-terraform-state-${local.region}-${local.account_id}"
  enable_versioning = var.enable_s3_versioning
  sse_algorithm     = "AES256"

  lifecycle_rules = [
    for rule in var.s3_lifecycle_rules : {
      id      = rule.id
      enabled = rule.enabled
      noncurrent_version_expiration = {
        noncurrent_days = rule.noncurrent_version_expiration_days
      }
      expiration = null
      transition = null
      filter     = {
        prefix = ""
        tags   = null
      }
    }
  ]

  common_tags = local.common_tags
  bucket_tags = {
    Name    = "Terraform State Bucket"
    Purpose = "terraform-backend"
  }
}
