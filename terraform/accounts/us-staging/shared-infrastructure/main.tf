# terraform/accounts/us-staging/shared-infrastructure/main.tf
# Shared infrastructure for us-staging account (Databricks workspaces)

# ==============================================================================
# VPC INFRASTRUCTURE
# ==============================================================================
# Network infrastructure for Databricks workspaces in us-staging
# - Private subnets for Databricks cluster networking
# - NAT Gateway for outbound internet access
# - VPC Endpoints for S3, STS, Secrets Manager access

module "vpc" {
  source = "../../../modules/vpc"

  project_name = var.project_name
  environment  = var.environment

  vpc_cidr             = var.vpc_cidr
  private_subnet_cidrs = var.private_subnet_cidrs
  public_subnet_cidrs  = var.public_subnet_cidrs

  enable_nat_gateway   = true
  single_nat_gateway   = true # Cost-saving for staging - use 1 NAT instead of 3
  enable_vpc_endpoints = true

  common_tags = var.common_tags

  # Databricks doesn't need custom Estuary ports
  estuary_custom_ports = []
}
