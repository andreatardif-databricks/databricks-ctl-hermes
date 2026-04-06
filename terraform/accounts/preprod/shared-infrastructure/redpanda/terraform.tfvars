# ==============================================================================
# PROJECT CONFIGURATION
# ==============================================================================

project_name = "hermes"
environment  = "preprod"
aws_region   = "us-east-1"

# ==============================================================================
# COMMON TAGS
# ==============================================================================

common_tags = {
  Project     = "hermes"
  Environment = "preprod"
  ManagedBy   = "terraform"
  Component   = "redpanda-cdc"
  Purpose     = "chimera-cdc-to-s3"
}

# ==============================================================================
# REDPANDA CLOUD CONFIGURATION
# ==============================================================================
# Note: API credentials are read from AWS Secrets Manager secret:
# "redpanda/cloud/api-credentials" (REDPANDA_CLIENT_ID, REDPANDA_CLIENT_SECRET)

redpanda_resource_group_name = "chimera-cdc-preprod-rg"
redpanda_network_name        = "chimera-cdc-preprod-network"
redpanda_cluster_name        = "ctl-chimera-preprod-cluster"
redpanda_throughput_tier     = "tier-2-aws-v3-arm"
redpanda_cidr_block          = "10.60.0.0/20"

# AWS Zone IDs (not AZ names) - use1-az1=us-east-1a, use1-az2=us-east-1b, use1-az4=us-east-1c
redpanda_zones          = ["use1-az1", "use1-az2", "use1-az4"]
redpanda_version        = "25.3"
redpanda_allow_deletion = true # Temporarily enabled to allow destroy/recreate (tags + version force replacement)

# ==============================================================================
# VPC PEERING - CHIMERA
# ==============================================================================
# VPC IDs are explicitly provided because multiple VPCs share the same CIDR blocks

chimera_dev_vpc_id   = "vpc-0c54bfe0171591ec3"
chimera_dev_vpc_cidr = "10.23.0.0/16"

chimera_stage_vpc_id   = "vpc-0ce9dfea631d5e12e"
chimera_stage_vpc_cidr = "10.24.0.0/16"

chimera_dev_db_security_group_id   = "sg-0bb988b6bef21d39a" # shared-chimera-dev-backend-sg
chimera_stage_db_security_group_id = "sg-0b3db35468702dda5" # shared-chimera-stg-backend-sg

# ==============================================================================
# VPC PEERING - US-STAGING PLATFORM DB (CROSS-ACCOUNT)
# ==============================================================================

us_staging_platformdb_vpc_id   = "vpc-331d0955"
us_staging_platformdb_vpc_cidr = "10.1.0.0/16"
us_staging_account_id          = "092841053073"

# ==============================================================================
# VPC PEERING - US-PRIMARY PLATFORM DB (CROSS-ACCOUNT)
# ==============================================================================

us_primary_platformdb_vpc_id   = "vpc-2f60de56"
us_primary_platformdb_vpc_cidr = "10.0.0.0/16"
us_primary_account_id          = "703136292488"
