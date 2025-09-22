output "estuary_setup_info" {
  description = "Information needed by Estuary for setup"
  value = module.estuary_vpc.estuary_setup_info
}

output "estuary_cross_account_vpc_endpoint_role_arn" {
  description = "ARN of the Estuary cross-account VPC endpoint access role"
  value       = module.estuary_iam.estuary_cross_account_role_arn
}

output "estuary_cross_account_role_arn" {
  description = "ARN of the cross-account role for Estuary (from IAM module)"
  value       = module.estuary_iam.estuary_cross_account_role_arn
}

output "estuary_cross_account_role_name" {
  description = "Name of the cross-account role for Estuary (from IAM module)"
  value       = module.estuary_iam.estuary_cross_account_role_name
}

# ==============================================================================
# ESTUARY DATA-PLANE INTEGRATION OUTPUTS (FROM MODULES)
# ==============================================================================

# S3 Data Storage (from storage module)
output "estuary_data_bucket_name" {
  description = "Name of the S3 bucket for Estuary data storage"
  value       = module.estuary_storage.bucket_name
}

output "estuary_data_bucket_arn" {
  description = "ARN of the S3 bucket for Estuary data storage"
  value       = module.estuary_storage.bucket_arn
}

# OIDC Provider (from oidc module)
output "estuary_oidc_provider_arn" {
  description = "ARN of the Estuary OIDC provider for web identity federation"
  value       = module.estuary_oidc.provider_arn
}

output "estuary_oidc_provider_url" {
  description = "URL of the Estuary OIDC provider"
  value       = module.estuary_oidc.provider_url
}

# Web Identity Role (from iam module)
output "estuary_web_identity_role_arn" {
  description = "ARN of the Estuary web identity role"
  value       = module.estuary_iam.estuary_web_identity_role_arn
}

output "estuary_web_identity_role_name" {
  description = "Name of the Estuary web identity role"
  value       = module.estuary_iam.estuary_web_identity_role_name
}

# Comprehensive Estuary Integration Summary
output "estuary_complete_integration_info" {
  description = "Complete Estuary integration information including VPC and data storage"
  value = {
    # VPC Information (from vpc module)
    vpc_info                  = module.estuary_vpc.estuary_setup_info
    cross_account_role_arn    = module.estuary_iam.estuary_cross_account_role_arn
    
    # Data Storage Information (from storage module)
    data_bucket_name          = module.estuary_storage.bucket_name
    data_bucket_arn          = module.estuary_storage.bucket_arn
    
    # OIDC Federation Information (from oidc module)
    oidc_provider_arn        = module.estuary_oidc.provider_arn
    oidc_provider_url        = module.estuary_oidc.provider_url
    
    # Web Identity Role (from iam module)
    web_identity_role_arn    = module.estuary_iam.estuary_web_identity_role_arn
    
    # Configuration Details
    data_plane_user_arn      = var.estuary_data_plane_user_arn
    flow_user_arn           = var.estuary_flow_user_arn
    external_id             = var.estuary_external_id
    region                  = data.aws_region.current.name
    account_id              = data.aws_caller_identity.current.account_id
  }
}

# ==============================================================================
# CHIMERA CROSS-ACCOUNT DATABASE ACCESS OUTPUTS
# ==============================================================================

# IAM role outputs for chimera database access
output "chimera_db_access_role_arn" {
  description = "ARN of the role that can access chimera database"
  value       = module.estuary_iam.chimera_db_access_role_arn
}

output "chimera_db_access_role_name" {
  description = "Name of the role that can access chimera database"
  value       = module.estuary_iam.chimera_db_access_role_name
}

# Database connection information
output "chimera_connection_info" {
  description = "Chimera database connection information"
  value       = module.chimera_database.connection_info
  sensitive   = false
}

# Connection scripts and code
output "chimera_connection_script" {
  description = "Shell script for connecting to chimera database"
  value       = module.chimera_database.connection_script
}

output "chimera_python_connection_code" {
  description = "Python code for chimera database connection"
  value       = module.chimera_database.python_connection_code
}
