# VPC Module for Estuary
module "estuary_vpc" {
  source = "../modules/vpc"
  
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

# IAM Module for Estuary cross-account access
module "estuary_iam" {
  source = "../modules/iam"
  
  estuary_account_id  = var.estuary_account_id
  estuary_external_id = var.estuary_external_id
  vpc_arn             = module.estuary_vpc.vpc_arn
  common_tags         = var.common_tags
}


