# ==============================================================================
# TERRAFORM STATE S3 BUCKET
# ==============================================================================
# Uses the shared storage module to create S3 bucket for Terraform state
# See: terraform/modules/storage/

module "terraform_state_bucket" {
  source = "../../modules/storage"

  bucket_name       = var.s3_bucket_name != null ? var.s3_bucket_name : "${var.project_name}-${var.environment}-terraform-state"
  enable_versioning = var.enable_s3_versioning
  sse_algorithm     = var.enable_kms_encryption ? "aws:kms" : "AES256"

  common_tags = local.common_tags
  bucket_tags = {
    Name    = "Terraform State Bucket"
    Purpose = "terraform-backend"
  }

  lifecycle_rules = var.enable_s3_lifecycle ? [
    {
      id      = "cleanup_old_versions"
      enabled = true
      noncurrent_version_expiration = {
        noncurrent_days = var.s3_noncurrent_version_expiration_days
      }
    }
  ] : []
}
