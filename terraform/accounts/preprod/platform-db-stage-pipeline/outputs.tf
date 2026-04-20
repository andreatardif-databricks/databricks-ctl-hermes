# ==============================================================================
# PLATFORMDB-TEST PIPELINE OUTPUTS
# ==============================================================================
# Note: S3 access is handled by the shared ctl-dev IAM user (AWS_ACCESS_KEY_ID_CTL_DEV).
# The IAM user and its secrets are managed in terraform/accounts/preprod/ctl-dev/.

output "s3_destination" {
  description = "S3 destination information"
  value = {
    bucket = var.redpanda_s3_bucket
    prefix = var.redpanda_s3_path_prefix
  }
}

output "vrd_pipelines" {
  description = "Map of VRD table name to pipeline details (one pipeline per table)"
  value = {
    for table, pipeline in module.redpanda_vrd_pipeline : table => {
      id    = pipeline.id
      name  = pipeline.display_name
      state = pipeline.state
    }
  }
}

output "non_vrd_pipeline" {
  description = "Shared non-VRD pipeline details"
  value = {
    id    = module.redpanda_non_vrd_pipeline.id
    name  = module.redpanda_non_vrd_pipeline.display_name
    state = module.redpanda_non_vrd_pipeline.state
  }
}
