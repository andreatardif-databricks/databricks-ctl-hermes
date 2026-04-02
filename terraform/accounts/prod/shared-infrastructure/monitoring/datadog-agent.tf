# terraform/accounts/prod/shared-infrastructure/monitoring/datadog-agent.tf
#
# Datadog Agent running on ECS Fargate that scrapes Redpanda Prometheus
# metrics and sends them to Datadog.
#
# Uses the same custom image from preprod ECR (shared across environments).
# Check configuration via Datadog autodiscovery labels (DATA-1980).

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
  environment  = "prod"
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

  cluster_name   = "hermes-prod-datadog-agent"
  container_name = "datadog-agent"
  # Shared image from preprod ECR -- same integration, config via autodiscovery labels
  container_image = "533267194638.dkr.ecr.us-east-1.amazonaws.com/hermes-preprod-datadog-agent-redpanda:latest"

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
    { name = "DD_TAGS", value = "env:prod cluster:ctl-chimera-prod-cluster service:redpanda team:data-eng" },
  ]

  # Datadog autodiscovery labels -- configures the Redpanda check dynamically.
  # %%env_%% syntax resolves environment variables injected by ECS from Secrets Manager.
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
      valueFrom = module.datadog_api_key_secret.secret_arn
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
    module.datadog_api_key_secret.secret_arn,
    module.redpanda_prometheus_secret.secret_arn,
  ]

  log_retention_days = 14

  common_tags = merge(var.common_tags, {
    Purpose = "redpanda-monitoring"
  })
}

# Datadog API key -- created by Terraform, populated manually.
# After apply, set the actual API key value in the AWS console or via CLI:
#   aws secretsmanager put-secret-value --secret-id "datadog/prod-integrations-api-key" \
#     --secret-string "YOUR_DD_API_KEY" --profile prod --region us-east-1
module "datadog_api_key_secret" {
  source = "../../../../modules/aws-secret-manager"

  secret_name        = "datadog/prod-integrations-api-key"
  secret_description = "Datadog API key for prod Redpanda monitoring agent"
  purpose_tag        = "redpanda-monitoring"
  common_tags        = var.common_tags

  secret_value          = "PLACEHOLDER -- set actual DD API key after apply"
  ignore_secret_changes = true
}
