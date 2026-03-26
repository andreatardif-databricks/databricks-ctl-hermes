# terraform/accounts/innovation-sandbox/shared-infrastructure/outputs.tf

###############################################################################
# VPC
###############################################################################

output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "private_subnet_ids" {
  description = "Private subnet IDs"
  value       = module.vpc.private_subnet_ids
}

output "public_subnet_ids" {
  description = "Public subnet IDs"
  value       = module.vpc.public_subnet_ids
}

###############################################################################
# EKS
###############################################################################

output "eks_cluster_id" {
  description = "EKS cluster name / ID"
  value       = module.eks.cluster_id
}

output "eks_cluster_endpoint" {
  description = "EKS API server endpoint"
  value       = module.eks.cluster_endpoint
}

output "eks_cluster_version" {
  description = "Kubernetes version running on the cluster"
  value       = module.eks.cluster_version
}

output "kubeconfig_command" {
  description = "Run this command to update your local kubeconfig for the cluster"
  value       = module.eks.kubeconfig_command
}

output "eks_oidc_provider_arn" {
  description = "OIDC provider ARN — used when creating additional IRSA roles outside this workspace"
  value       = module.eks.oidc_provider_arn
}

output "eks_oidc_issuer_url" {
  description = "OIDC issuer URL for the cluster"
  value       = module.eks.cluster_oidc_issuer_url
}

output "eks_node_security_group_id" {
  description = "Security group ID attached to EKS managed node groups"
  value       = module.eks.node_security_group_id
}

###############################################################################
# RDS PostgreSQL
###############################################################################

output "rds_endpoint" {
  description = "RDS PostgreSQL endpoint (host:port)"
  value       = "${aws_db_instance.postgres.address}:${aws_db_instance.postgres.port}"
}

output "rds_address" {
  description = "RDS PostgreSQL hostname"
  value       = aws_db_instance.postgres.address
}

output "rds_port" {
  description = "RDS PostgreSQL port"
  value       = aws_db_instance.postgres.port
}

output "rds_db_name" {
  description = "Default database name"
  value       = aws_db_instance.postgres.db_name
}

###############################################################################
# Secrets Manager
###############################################################################

output "db_secret_arn" {
  description = "ARN of the Secrets Manager secret holding DB credentials"
  value       = module.db_secret.secret_arn
}

output "db_secret_name" {
  description = "Name of the Secrets Manager secret holding DB credentials"
  value       = module.db_secret.secret_name
}

###############################################################################
# ECR
###############################################################################

output "ecr_dev_intel_repository_url" {
  description = "ECR repository URL for the dev-intel image (used by API and sync CronJobs)"
  value       = module.ecr_dev_intel.repository_url
}

###############################################################################
# IRSA Role ARNs
###############################################################################

output "lbc_irsa_role_arn" {
  description = "IAM role ARN for the AWS Load Balancer Controller — use in the LBC Helm values"
  value       = module.lbc_irsa_role.role_arn
}

output "eso_irsa_role_arn" {
  description = "IAM role ARN for the External Secrets Operator — use in the ESO Helm values"
  value       = module.eso_irsa_role.role_arn
}
