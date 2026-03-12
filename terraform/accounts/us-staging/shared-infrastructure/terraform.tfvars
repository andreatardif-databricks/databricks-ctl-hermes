# terraform/accounts/us-staging/shared-infrastructure/terraform.tfvars

project_name = "hermes"
environment  = "us-staging"
aws_region   = "us-east-1"

# VPC CIDR block for Databricks workspaces
# Using 10.190.x.x range to avoid TGW conflicts (10.0-15, 10.18, 10.23-24,
# 10.50, 10.99, 10.131-132, 10.171-181, 10.201 are in use)
vpc_cidr = "10.190.0.0/16"

# Private subnets for Databricks cluster networking (3 AZs)
# Using /19 subnets to allow for large clusters
private_subnet_cidrs = [
  "10.190.0.0/19",  # us-east-1a
  "10.190.32.0/19", # us-east-1b
  "10.190.64.0/19"  # us-east-1c
]

# Public subnets for NAT Gateway
public_subnet_cidrs = [
  "10.190.128.0/24", # us-east-1a
  "10.190.129.0/24", # us-east-1b
  "10.190.130.0/24"  # us-east-1c
]

# Two-run requirement for IAM role self-assuming
# Set to true for FIRST apply (creates role without self-reference)
# Set to false for SECOND apply (adds self-assuming trust policy)
first_run = false

# Databricks account ID for Unity Catalog External ID
databricks_account_id = "2d75495c-f726-4a26-92a0-4d969b1874be"

service_credential_role_name = "hermes-ctl-stage-us-east-1-service-credentials-secrets"

common_tags = {
  Project     = "hermes"
  Environment = "us-staging"
  ManagedBy   = "terraform"
  Component   = "shared-infrastructure"
}
