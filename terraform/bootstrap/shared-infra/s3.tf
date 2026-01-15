# ==============================================================================
# S3 BUCKET FOR TERRAFORM STATE
# ==============================================================================
# Bucket: hermes-shared-infra-terraform-state
#
# This bucket stores state for:
# - terraform/datadog/ (Datadog indexes and RBAC)
# - terraform/spacelift/shared-infra/* (Spacelift stack configs)
# - bootstrap/shared-infra/ (this bootstrap, after migration)
# - Any future shared-infra terraform

module "terraform_state_bucket" {
  source = "../../modules/storage"

  bucket_name       = "${var.project_name}-${var.environment}-terraform-state"
  enable_versioning = true
  sse_algorithm     = "AES256"

  lifecycle_rules = [
    {
      id      = "cleanup_old_state_versions"
      enabled = true
      noncurrent_version_expiration = {
        noncurrent_days = 90
      }
    }
  ]

  common_tags = local.common_tags
  bucket_tags = {
    Name    = "Terraform State Bucket"
    Purpose = "terraform-backend"
  }
}
