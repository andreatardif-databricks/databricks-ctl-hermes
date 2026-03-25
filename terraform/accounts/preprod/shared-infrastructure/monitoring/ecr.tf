# terraform/accounts/preprod/shared-infrastructure/monitoring/ecr.tf
#
# ECR repository for the custom Datadog Agent image
# (needs datadog-redpanda integration pre-installed).
# The image is built and pushed from the Forge repo.

module "datadog_agent_ecr" {
  source = "../../../../modules/ecr"

  project_name    = var.project_name
  environment     = var.environment
  repository_name = "datadog-agent-redpanda"

  scan_on_push                    = true
  enable_default_lifecycle_policy = true
  max_image_count                 = 5
  untagged_image_expiration_days  = 7

  common_tags = var.common_tags
}
