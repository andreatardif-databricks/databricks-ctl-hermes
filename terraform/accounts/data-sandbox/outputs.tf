# terraform/accounts/data-sandbox/outputs.tf
# Outputs for Chimera Cross-Account Database Access Infrastructure

# ==============================================================================
# CHIMERA CROSS-ACCOUNT DATABASE ACCESS
# ==============================================================================

output "chimera_db_access_role_arn" {
  description = "ARN of the role that can access chimera database"
  value       = module.chimera_iam.chimera_db_access_role_arn
}

output "chimera_db_access_role_name" {
  description = "Name of the role that can access chimera database"
  value       = module.chimera_iam.chimera_db_access_role_name
}

# ==============================================================================
# DATABASE CONNECTION INFORMATION
# ==============================================================================

output "chimera_connection_info" {
  description = "Information needed to connect to chimera database"
  value = {
    role_arn           = module.chimera_iam.chimera_db_access_role_arn
    external_id        = var.chimera_external_id
    database_endpoint  = var.chimera_db_endpoint
    database_name      = var.chimera_database_name
    database_user      = var.chimera_database_user
  }
  sensitive = true
}

# ==============================================================================
# USAGE GUIDE AND REFERENCES
# ==============================================================================

output "chimera_usage_guide" {
  description = "Instructions for using the chimera cross-account access"
  value = <<-EOT
To use this infrastructure for chimera database access:

1. Assume the IAM role:
   aws sts assume-role --role-arn ${module.chimera_iam.chimera_db_access_role_arn} --role-session-name chimera-db-session --external-id ${var.chimera_external_id}

2. Use the returned credentials to connect to the database:
   Database: ${var.chimera_db_endpoint}:5432/${var.chimera_database_name}
   User: ${var.chimera_database_user}
   
For detailed documentation, see: docs/chimera-terraform-infrastructure.md
EOT
}

output "operations_reference" {
  description = "Reference information for operations and troubleshooting"
  value = {
    iam_role_arn       = module.chimera_iam.chimera_db_access_role_arn
    chimera_account_id = var.chimera_account_id
    database_endpoint  = var.chimera_db_endpoint
    environment        = var.environment
  }
}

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
# EKS OUTPUTS
# ==============================================================================

output "eks_cluster_id" {
  description = "EKS cluster ID/name"
  value       = module.airbyte_eks.cluster_id
}

output "eks_cluster_endpoint" {
  description = "EKS cluster API endpoint"
  value       = module.airbyte_eks.cluster_endpoint
}

output "eks_cluster_version" {
  description = "EKS cluster Kubernetes version"
  value       = module.airbyte_eks.cluster_version
}

output "eks_cluster_oidc_issuer_url" {
  description = "OIDC issuer URL for IRSA (IAM Roles for Service Accounts)"
  value       = module.airbyte_eks.cluster_oidc_issuer_url
}

output "eks_oidc_provider_arn" {
  description = "ARN of OIDC provider for EKS cluster"
  value       = module.airbyte_eks.oidc_provider_arn
}

output "eks_node_security_group_id" {
  description = "Security group ID for EKS worker nodes"
  value       = module.airbyte_eks.node_security_group_id
}

output "eks_kubeconfig_command" {
  description = "Command to configure kubectl for this cluster"
  value       = module.airbyte_eks.kubeconfig_command
}

output "eks_setup_instructions" {
  description = "Instructions for connecting to EKS cluster and deploying Airbyte"
  value = <<-EOT

=============================================================================
EKS Cluster Setup Complete!
=============================================================================

CLUSTER INFO:
  Name:     ${module.airbyte_eks.cluster_id}
  Endpoint: ${module.airbyte_eks.cluster_endpoint}
  Version:  ${module.airbyte_eks.cluster_version}

NEXT STEPS:

1. Configure kubectl to connect to the cluster:
   ${module.airbyte_eks.kubeconfig_command}

2. Verify cluster access:
   kubectl get nodes
   kubectl get namespaces

3. Deploy Airbyte using Helm:
   cd kubernetes/airbyte

   # Add Airbyte Helm repository
   helm repo add airbyte https://airbytehq.github.io/helm-charts
   helm repo update

   # Install Airbyte
   helm install airbyte airbyte/airbyte \
     --namespace airbyte \
     --create-namespace \
     --values values-sandbox.yaml \
     --timeout 10m

4. Monitor deployment:
   kubectl get pods -n airbyte -w

5. Get Airbyte UI LoadBalancer URL:
   kubectl get svc -n airbyte airbyte-webapp-svc

6. Access Airbyte UI (may take a few minutes):
   Default credentials - Username: airbyte, Password: password
   ⚠️  CHANGE THE DEFAULT PASSWORD IMMEDIATELY!

DOCUMENTATION:
  - EKS Module: terraform/modules/compute/eks/README.md
  - Airbyte Deployment: kubernetes/airbyte/README.md

=============================================================================
EOT
}
