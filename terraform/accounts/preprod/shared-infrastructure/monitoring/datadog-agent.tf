# terraform/accounts/preprod/shared-infrastructure/monitoring/datadog-agent.tf
#
# Datadog Agent running on ECS Fargate that scrapes Redpanda Prometheus
# metrics and sends them to Datadog.
#
# The agent uses a custom image (from ECR) with the datadog-redpanda
# integration pre-installed. The image is built in the Forge repo.

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# Security group -- outbound HTTPS only (scrape RP + push to DD)
module "datadog_agent_sg" {
  source = "../../../../modules/networking/security_group"

  project_name = "hermes"
  environment  = "preprod"
  name         = "datadog-agent"
  description  = "Datadog Agent - outbound HTTPS for Redpanda scraping and DD API"
  vpc_id       = data.aws_vpc.default.id
  purpose      = "redpanda-monitoring"

  egress_rules = [
    {
      description = "HTTPS to Redpanda Cloud + Datadog API"
      from_port   = 443
      to_port     = 443
      protocol    = "tcp"
      cidr_blocks = ["0.0.0.0/0"]
    }
  ]

  common_tags = var.common_tags
}

module "datadog_agent" {
  source = "../../../../modules/compute/ecs-agent"

  cluster_name    = "hermes-preprod-datadog-agent"
  container_name  = "datadog-agent"
  container_image = "${module.datadog_agent_ecr.repository_url}:latest"

  cpu    = 256 # 0.25 vCPU
  memory = 512 # 512 MiB

  subnet_ids         = slice(data.aws_subnets.default.ids, 0, 2)
  security_group_ids = [module.datadog_agent_sg.security_group_id]
  assign_public_ip   = true # Default VPC public subnets

  environment_variables = [
    { name = "DD_SITE", value = "datadoghq.com" },
    { name = "DD_LOGS_ENABLED", value = "false" },
    { name = "DD_APM_ENABLED", value = "false" },
    { name = "DD_PROCESS_AGENT_ENABLED", value = "false" },
    # Tags for metric partitioning in Datadog
    { name = "DD_TAGS", value = "env:preprod cluster:ctl-chimera-preprod-cluster service:redpanda team:data-eng" },
  ]

  # Datadog autodiscovery labels -- configures the Redpanda check dynamically.
  # %%env_%% syntax resolves environment variables injected by ECS from Secrets Manager.
  # This replaces the hardcoded conf.yaml in the Docker image (DATA-1980).
  docker_labels = {
    "com.datadoghq.ad.check_names"  = jsonencode(["redpanda"])
    "com.datadoghq.ad.init_configs" = jsonencode([{}])
    "com.datadoghq.ad.instances" = jsonencode([{
      openmetrics_endpoint                = "%%env_RP_PROMETHEUS_ENDPOINT%%"
      use_openmetrics                     = true
      auth_type                           = "basic"
      username                            = "%%env_RP_PROMETHEUS_USERNAME%%"
      password                            = "%%env_RP_PROMETHEUS_PASSWORD%%"
      tls_verify                          = true
      collect_counters_with_distributions = true
      min_collection_interval             = 15
      extra_metrics = [
        "input_received", "input_latency_ns", "input_connection_up",
        "input_connection_failed", "input_connection_lost",
        "output_sent", "output_batch_sent", "output_error",
        "output_latency_ns", "output_connection_up",
        "output_connection_failed", "output_connection_lost",
        "processor_received", "processor_sent", "processor_batch_received",
        "processor_batch_sent", "processor_error", "processor_latency_ns",
        "batch_created",
        "http_request_code_2xx", "http_request_code_4xx", "http_request_code_5xx",
        "http_request_latency_ns",
        "cache_success", "cache_error", "cache_not_found", "cache_duplicate",
        "cache_latency_ns",
        "rate_limit_checked", "rate_limit_error", "rate_limit_triggered",
      ]
    }])
  }

  secrets = [
    {
      name      = "DD_API_KEY"
      valueFrom = data.aws_secretsmanager_secret.datadog_api_key.arn
    },
    {
      name      = "RP_PROMETHEUS_ENDPOINT"
      valueFrom = "${module.redpanda_prometheus_secret.secret_arn}:endpoint::"
    },
    {
      name      = "RP_PROMETHEUS_USERNAME"
      valueFrom = "${module.redpanda_prometheus_secret.secret_arn}:username::"
    },
    {
      name      = "RP_PROMETHEUS_PASSWORD"
      valueFrom = "${module.redpanda_prometheus_secret.secret_arn}:password::"
    },
  ]

  secret_arns = [
    data.aws_secretsmanager_secret.datadog_api_key.arn,
    module.redpanda_prometheus_secret.secret_arn,
  ]

  log_retention_days = 14

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-monitoring"
  })
}

# Reference the existing Datadog API key secret
data "aws_secretsmanager_secret" "datadog_api_key" {
  name = "datadog/preprod-integrations-api-key"
}
