# Chimera Cross-Account Database Access Infrastructure
# This configuration sets up the necessary IAM infrastructure for secure
# cross-account access to the Chimera database from the data-sandbox account.
# IAM Module - Cross-account roles and policies for Chimera database access
module "chimera_iam" {
  source = "../../modules/iam/chimera"
  
  # Chimera Cross-Account Database Access
  chimera_account_id    = var.chimera_account_id
  chimera_environment   = var.chimera_environment
  chimera_external_id   = var.chimera_external_id
  
  common_tags          = var.common_tags
}

# Database connection module for chimera access
module "chimera_database" {
  source = "../../modules/database"
  
  chimera_account_id  = var.chimera_account_id
  chimera_environment = var.chimera_environment
  database_name       = var.chimera_database_name
  database_user       = var.chimera_database_user
  region              = var.aws_region
  chimera_external_id = var.chimera_external_id
  common_tags         = var.common_tags
}

# VPC Module for Estuary
module "estuary_vpc" {
  source = "../../modules/vpc"

  project_name = var.project_name
  environment  = var.environment
  
  # VPC Configuration
  vpc_cidr             = "10.0.0.0/16"
  private_subnet_cidrs = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  public_subnet_cidrs  = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]
  
  # Features
  enable_nat_gateway    = true
  enable_vpc_endpoints  = true
  
  # Tagging
  common_tags = var.common_tags
}

# S3 Storage Module for Estuary data
module "estuary_storage" {
  source = "../../modules/storage"

  project_name                  = var.project_name
  environment                   = var.environment
  estuary_data_plane_user_arn   = var.estuary_data_plane_user_arn
  estuary_flow_user_arn         = var.estuary_flow_user_arn
  common_tags                   = var.common_tags
}

# OIDC Module for Estuary web identity federation
module "estuary_oidc" {
  source = "../../modules/oidc/estuary"

  estuary_oidc_issuer_url    = var.estuary_oidc_issuer_url
  estuary_oidc_thumbprints   = var.estuary_oidc_thumbprints
  common_tags                = var.common_tags
}

# IAM Module for Estuary cross-account access and web identity
module "estuary_iam" {
  source = "../../modules/iam/estuary"

  estuary_account_id           = var.estuary_account_id
  estuary_external_id          = var.estuary_external_id
  vpc_arn                      = module.estuary_vpc.vpc_arn

  # Web Identity Federation
  oidc_provider_arn           = module.estuary_oidc.provider_arn
  estuary_oidc_condition_key  = var.estuary_oidc_condition_key
  estuary_oidc_subject_condition = var.estuary_oidc_subject_condition
  data_bucket_arn             = module.estuary_storage.bucket_arn

  common_tags                 = var.common_tags
}

