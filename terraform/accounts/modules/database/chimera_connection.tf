# terraform/accounts/modules/database/chimera_connection.tf
#
# This module provides connection details and helper scripts for accessing the chimera database

# Local values for connection details
locals {
  cross_account_role_arn = "arn:aws:iam::${var.chimera_account_id}:role/chimera-${var.chimera_environment}-cross-account-db-${var.database_user}"
  
  # Real cluster endpoint from chimera-dev account
  cluster_endpoint = var.chimera_account_id != "" ? "shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com" : "UPDATE_ME.rds.amazonaws.com"
  cluster_port     = 5432
}
