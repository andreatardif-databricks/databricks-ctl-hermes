# ==============================================================================
# PLATFORMDB-TEST SYNTHETIC OUTPUTS
# ==============================================================================

output "redpanda_db_role_arn" {
  description = "IAM role ARN for Redpanda to assume for RDS IAM auth (synthetic data)"
  value       = module.redpanda_platformdb_test_synthetic_db_role.role_arn
}
