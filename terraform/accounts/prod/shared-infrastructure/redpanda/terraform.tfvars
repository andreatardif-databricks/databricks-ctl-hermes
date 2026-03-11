# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "prod"
aws_region   = "us-east-1"

# ==============================================================================
# COMMON TAGS
# ==============================================================================

common_tags = {
  Project     = "hermes"
  Environment = "prod"
  Region      = "us-east-1"
  ManagedBy   = "terraform"
  Component   = "redpanda-cdc"
  Purpose     = "chimera-cdc-to-s3"
}

# ==============================================================================
# REDPANDA CLOUD CONFIGURATION
# ==============================================================================
# Note: API credentials are read from AWS Secrets Manager secret:
# "redpanda/cloud/api-credentials" (REDPANDA_CLIENT_ID, REDPANDA_CLIENT_SECRET)

redpanda_resource_group_name = "chimera-cdc-prod-rg"
redpanda_network_name        = "chimera-cdc-prod-network"
redpanda_cluster_name        = "ctl-chimera-prod-cluster"
redpanda_throughput_tier     = "tier-2-aws-v3-arm"
redpanda_cidr_block          = "10.62.0.0/20"

# AWS Zone IDs (not AZ names) - use1-az1=us-east-1a, use1-az2=us-east-1b, use1-az4=us-east-1c
redpanda_zones          = ["use1-az1", "use1-az2", "use1-az4"]
redpanda_version        = "25.3"
redpanda_allow_deletion = true

# ==============================================================================
# VPC PEERING - CHIMERA PROD
# ==============================================================================
# TODO: Uncomment and fill in after Redpanda cluster is created

# chimera_prod_vpc_id   = "TODO"
# chimera_prod_vpc_cidr = "10.25.0.0/16"
# chimera_prod_db_security_group_id = "TODO" # shared-chimera-prod-backend-sg
