# terraform/accounts/data-sandbox/terraform.tfvars


# Project Configuration
project_name = "hermes"
environment  = "data-sandbox"

# ==============================================================================
# CHIMERA CROSS-ACCOUNT DATABASE ACCESS CONFIGURATION
# ==============================================================================
# chimera account ID from your chimera-dev environment
chimera_account_id    = "533267194638"
chimera_environment   = "dev"
chimera_database_name = "chimera_backend"
chimera_database_user = "chimera_data_eng_ro"
chimera_external_id   = "hermes-sandbox-chimera-access"

# Transit Gateway Route Table ID (managed by shared-infra account)
# NOTE: The route table association is managed by shared-infra account, not data-sandbox
# The attachment is already associated with tgw-rtb-07f15d0492a010114
# Setting to null prevents Terraform from trying to manage cross-account resource
transit_gateway_route_table_id = null

# Estuary Configuration
estuary_account_id  = "770785070253" # Estuary's AWS account ID
estuary_external_id = "estuary-ctl-external-7860p"

# ==============================================================================
# JMETER EC2 CONFIGURATION
# ==============================================================================
jmeter_key_name = "hermes-jmeter-apasha"

# ==============================================================================
# REDPANDA CLOUD CONFIGURATION
# ==============================================================================
# Note: API credentials are read from AWS Secrets Manager secret:
# "redpanda/cloud/api-credentials" (REDPANDA_CLIENT_ID, REDPANDA_CLIENT_SECRET)

# ------------------------------------------------------------------------------
# VPC Configuration - Creating New VPC
# ------------------------------------------------------------------------------
redpanda_use_existing_vpc = false

# New VPC CIDR Configuration
# Selected 10.51.0.0/16 to avoid conflicts with:
#   - Hermes VPC: 10.0.0.0/16
#   - Existing Redpanda VPC: 10.50.0.0/16
#   - Chimera Dev VPC: 10.23.0.0/16
redpanda_new_vpc_cidr = "10.51.0.0/16"

# Note: Subnet CIDRs will use defaults from redpanda_vpc_config.tf (10.51.1-3.0/24 and 10.51.11-13.0/24)

# Legacy variables (not used when creating new VPC, kept for backwards compatibility)
redpanda_existing_vpc_id          = null
redpanda_existing_subnet_ids      = []
redpanda_existing_route_table_ids = []

# ------------------------------------------------------------------------------
# Redpanda Resources (All New Resources)
# ------------------------------------------------------------------------------
redpanda_resource_group_name = "chimera-cdc-new-vpc-rg"
redpanda_network_name        = "chimera-cdc-new-vpc-network"
redpanda_cluster_name        = "chimera-cdc-new-vpc-cluster"
redpanda_throughput_tier     = "tier-2-aws-v3-arm"
# AWS Zone IDs (not AZ names) - use1-az1=us-east-1a, use1-az2=us-east-1b, use1-az4=us-east-1c
redpanda_zones               = ["use1-az1", "use1-az2", "use1-az4"]
redpanda_version             = "25.3.5"
redpanda_allow_deletion      = true # Dev environment

# ------------------------------------------------------------------------------
# PostgreSQL Source Configuration
# ------------------------------------------------------------------------------
postgres_dsn                   = "postgres://redpanda_cdc_iam@shared-chimera-dev-backend.cluster-cbysgk6e0u2x.us-east-1.rds.amazonaws.com:5432/chimera_backend?sslmode=require"
postgres_tables                = ["public.follow_up_prompts_dedryrun", "public.follow_ups_dedryrun", "public.follow_up_attempts_dedryrun"]
postgres_slot_name             = "redpanda_new_vpc_slot"
postgres_publication_name      = "redpanda_new_vpc_pub"
postgres_snapshot_mode         = "initial" # stream_snapshot: true in config
postgres_use_iam_auth          = true
chimera_cross_account_role_arn = "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-redpanda_cdc_iam"

# ------------------------------------------------------------------------------
# S3 Destination Configuration
# ------------------------------------------------------------------------------
redpanda_s3_bucket          = "redpanda-ingest-raw"
redpanda_s3_path_prefix     = "new-vpc-cdc/"
redpanda_s3_use_iam_role    = true
redpanda_s3_batching_count  = 10
redpanda_s3_batching_period = "10s"
redpanda_s3_batching_size   = 10485760 # 10MB

# ------------------------------------------------------------------------------
# Pipeline Configuration
# ------------------------------------------------------------------------------
redpanda_pipeline_name   = "chimera-cdc-new-vpc-pipeline"
redpanda_pipeline_state  = "stopped" # Start as stopped, enable after testing
redpanda_pipeline_memory = "2Gi"
redpanda_pipeline_cpu    = "1000m"
