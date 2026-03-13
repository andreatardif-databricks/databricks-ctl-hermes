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
  Component   = "platformdb-test"
  Purpose     = "mysql-cdc-validation"
  JiraTicket  = "DATA-1873"
  Temporary   = "true"
}

# ==============================================================================
# VPC CONFIGURATION
# ==============================================================================
# 10.40.0.0/16 - no conflicts with any existing VPCs across accounts

vpc_cidr = "10.40.0.0/16"

private_subnet_cidrs = [
  "10.40.1.0/24", # us-east-1a
  "10.40.2.0/24", # us-east-1b
  "10.40.3.0/24", # us-east-1c
]

# ==============================================================================
# REDPANDA PEERING
# ==============================================================================

redpanda_cidr_block = "10.60.0.0/20"

# ==============================================================================
# RDS CONFIGURATION
# ==============================================================================
# Snapshot copied from us-staging (092841053073) and re-encrypted with preprod KMS key
# Source: rds:platform-db-us-east-1-stage-2026-03-12-02-12

snapshot_identifier = "platformdb-staging-copy-20260312"
rds_instance_class  = "db.t4g.medium"
