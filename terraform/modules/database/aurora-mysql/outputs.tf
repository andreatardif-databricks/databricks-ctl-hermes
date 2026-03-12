output "security_group_id" {
  description = "ID of the MySQL security group"
  value       = aws_security_group.this.id
}

output "security_group_name" {
  description = "Name of the MySQL security group"
  value       = aws_security_group.this.name
}

output "db_subnet_group_name" {
  description = "Name of the DB subnet group"
  value       = aws_db_subnet_group.this.name
}

output "cluster_parameter_group_name" {
  description = "Name of the cluster parameter group"
  value       = aws_rds_cluster_parameter_group.this.name
}
