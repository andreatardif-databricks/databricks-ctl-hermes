# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"

# ==============================================================================
# CONVERSATION SIMULATOR API GATEWAY CONFIGURATION
# ==============================================================================

workspace_name = "ctl-dev"

# ==============================================================================
# API GATEWAY STAGES
# ==============================================================================
# Statically defined until Lambda is migrated from wakanda to hermes repo
# TODO: lift and shift lambda from wakanda to hermes -> https://crisistextline.atlassian.net/browse/DATA-1636
stages = {
  dev = {
    lambda_host = "ea4e7cnvfjywsneupnuvh3vpx40iackl.lambda-url.us-east-1.on.aws"
    description = "Development stage for Conversation Simulator API"
    # Execution logging - verbose for dev
    logging_level      = "INFO"
    data_trace_enabled = true
    metrics_enabled    = true
  }
}

# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project     = "hermes"
  Environment = "preprod"
  ManagedBy   = "terraform"
  Component   = "convosim-api"
  Purpose     = "lambda-function-url-proxy"
}

# ==============================================================================
# REDPANDA CLOUD CONFIGURATION
# ==============================================================================
# Note: API credentials are read from AWS Secrets Manager secret:
# "redpanda/cloud/api-credentials" (REDPANDA_CLIENT_ID, REDPANDA_CLIENT_SECRET)

# ------------------------------------------------------------------------------
# VPC Configuration - Creating New VPC for Preprod
# ------------------------------------------------------------------------------
redpanda_use_existing_vpc = false

# New VPC CIDR Configuration
# Selected 10.60.0.0/16 for preprod to avoid conflicts with:
#   - Hermes VPC: 10.0.0.0/16
#   - Data Sandbox VPC: 10.51.0.0/16
#   - Chimera Dev VPC: 10.23.0.0/16
redpanda_new_vpc_cidr = "10.60.0.0/16"
redpanda_new_vpc_name = "redpanda-cdc-preprod-vpc"

# Subnet CIDRs (will use defaults from redpanda_vpc_config.tf if not specified)
redpanda_public_subnet_cidrs  = ["10.60.1.0/24", "10.60.2.0/24", "10.60.3.0/24"]
redpanda_private_subnet_cidrs = ["10.60.11.0/24", "10.60.12.0/24", "10.60.13.0/24"]

# Legacy variables (not used when creating new VPC)
redpanda_existing_vpc_id          = null
redpanda_existing_subnet_ids      = []
redpanda_existing_route_table_ids = []

# ------------------------------------------------------------------------------
# Redpanda Resources
# ------------------------------------------------------------------------------
redpanda_resource_group_name = "chimera-cdc-preprod-rg"
redpanda_network_name        = "chimera-cdc-preprod-network"
redpanda_cluster_name        = "ctl-chimera-preprod-cluster"
redpanda_throughput_tier     = "tier-2-aws-v3-arm"
# AWS Zone IDs (not AZ names) - use1-az1=us-east-1a, use1-az2=us-east-1b, use1-az4=us-east-1c
redpanda_zones          = ["use1-az1", "use1-az2", "use1-az4"]
redpanda_version        = "25.3.5"
redpanda_allow_deletion = false # Preprod environment - be careful!
