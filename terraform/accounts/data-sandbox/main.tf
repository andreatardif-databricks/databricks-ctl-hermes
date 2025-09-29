# Chimera Cross-Account Database Access Infrastructure
# This configuration sets up the necessary infrastructure for secure
# cross-account access to the Chimera database from the data-sandbox account.

# VPC Module - Network infrastructure for secure database connectivity
module "chimera_vpc" {
  source = "../../modules/vpc"
  
  project_name = var.project_name
  environment  = var.environment
  
  # VPC Configuration for Chimera access
  vpc_cidr             = "10.0.0.0/16"
  private_subnet_cidrs = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  public_subnet_cidrs  = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]
  
  # Features needed for database connectivity
  enable_nat_gateway    = true
  enable_vpc_endpoints  = true
  
  # Tagging
  common_tags = var.common_tags
}

# IAM Module - Cross-account roles and policies for Chimera database access
module "chimera_iam" {
  source = "../../modules/iam"
  
  # Chimera Cross-Account Database Access
  chimera_account_id    = var.chimera_account_id
  chimera_environment   = var.chimera_environment
  chimera_external_id   = var.chimera_external_id
  vpc_arn              = module.chimera_vpc.vpc_arn
  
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


