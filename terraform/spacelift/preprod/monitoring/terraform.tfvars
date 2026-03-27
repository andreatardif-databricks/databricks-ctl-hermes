# Spacelift Stack Configuration for preprod/monitoring
# This stack manages the Datadog Agent ECS deployment and Redpanda monitoring infra

stack_name        = "hermes-preprod-monitoring"
stack_description = "Redpanda cluster monitoring infrastructure -- Datadog Agent on ECS Fargate scraping Prometheus metrics"

repository   = "hermes"
branch       = "main"
project_root = "terraform/accounts/preprod/shared-infrastructure/monitoring"

autodeploy        = false
terraform_version = "1.10.6"

labels = ["hermes", "preprod", "monitoring", "datadog", "redpanda", "github"]

create_aws_integration = true
# IAM role created by terraform/bootstrap/preprod/spacelift.tf
aws_role_arn = "arn:aws:iam::533267194638:role/hermes-preprod-spacelift-deploy"

# DataEng Spacelift space
space_id = "hermes-01K70EXQZMX84E859QSVVS2TFW"

# Worker pool
worker_pool_id = "01JK9J498KJQXQ3S4QWQ0TJ1GV"
