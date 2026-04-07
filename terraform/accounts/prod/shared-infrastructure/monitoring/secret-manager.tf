# terraform/accounts/prod/shared-infrastructure/monitoring/secret-manager.tf
#
# Secrets for Redpanda Prometheus monitoring.
# The secret structure is managed by Terraform; the actual password
# is populated manually from the Redpanda Cloud console.

module "redpanda_prometheus_secret" {
  source = "../../../../modules/aws-secret-manager"

  secret_name        = "redpanda/prod/prometheus-endpoint"
  secret_description = "Redpanda Cloud prod cluster Prometheus credentials for Datadog monitoring"
  purpose_tag        = "redpanda-monitoring"
  common_tags        = var.common_tags

  # Populated manually from Redpanda Cloud console.
  # Contains: endpoint, username, password, cluster_name
  secret_value = jsonencode({
    endpoint     = "PLACEHOLDER -- populate from Redpanda Cloud console"
    username     = "prometheus"
    password     = "PLACEHOLDER"
    cluster_name = "ctl-chimera-prod-cluster"
  })
  ignore_secret_changes = true
}
