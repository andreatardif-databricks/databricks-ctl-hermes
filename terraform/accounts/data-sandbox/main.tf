# Chimera Cross-Account Database Access Infrastructure
# This configuration sets up the necessary IAM infrastructure for secure
# cross-account access to the Chimera database from the data-sandbox account.
# IAM Module - Cross-account roles and policies for Chimera database access
module "chimera_iam" {
  source = "../../modules/iam"
  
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


