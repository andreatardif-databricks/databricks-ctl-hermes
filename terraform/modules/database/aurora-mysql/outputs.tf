# ==============================================================================
# AURORA MYSQL MODULE - OUTPUTS
# ==============================================================================

# ------------------------------------------------------------------------------
# CLUSTER
# ------------------------------------------------------------------------------

output "cluster_identifier" {
  description = "Aurora MySQL cluster identifier"
  value       = aws_rds_cluster.this.cluster_identifier
}

output "cluster_arn" {
  description = "Aurora MySQL cluster ARN"
  value       = aws_rds_cluster.this.arn
}

output "cluster_resource_id" {
  description = "Aurora MySQL cluster resource ID (used for IAM auth)"
  value       = aws_rds_cluster.this.cluster_resource_id
}

output "cluster_endpoint" {
  description = "Aurora MySQL cluster writer endpoint"
  value       = aws_rds_cluster.this.endpoint
}

output "cluster_reader_endpoint" {
  description = "Aurora MySQL cluster reader endpoint"
  value       = aws_rds_cluster.this.reader_endpoint
}

output "cluster_port" {
  description = "Aurora MySQL cluster port"
  value       = aws_rds_cluster.this.port
}

output "cluster_master_username" {
  description = "Aurora MySQL cluster master username"
  value       = aws_rds_cluster.this.master_username
}

# ------------------------------------------------------------------------------
# INSTANCES
# ------------------------------------------------------------------------------

output "instance_identifiers" {
  description = "List of Aurora MySQL instance identifiers"
  value       = aws_rds_cluster_instance.this[*].identifier
}

output "instance_endpoints" {
  description = "List of Aurora MySQL instance endpoints"
  value       = aws_rds_cluster_instance.this[*].endpoint
}

# ------------------------------------------------------------------------------
# SECURITY GROUP
# ------------------------------------------------------------------------------

output "security_group_id" {
  description = "ID of the MySQL security group"
  value       = aws_security_group.this.id
}

output "security_group_name" {
  description = "Name of the MySQL security group"
  value       = aws_security_group.this.name
}

# ------------------------------------------------------------------------------
# SUBNET GROUP
# ------------------------------------------------------------------------------

output "db_subnet_group_name" {
  description = "Name of the DB subnet group"
  value       = aws_db_subnet_group.this.name
}

# ------------------------------------------------------------------------------
# PARAMETER GROUP
# ------------------------------------------------------------------------------

output "cluster_parameter_group_name" {
  description = "Name of the cluster parameter group"
  value       = aws_rds_cluster_parameter_group.this.name
}
