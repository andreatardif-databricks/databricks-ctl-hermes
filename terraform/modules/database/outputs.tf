# terraform/accounts/modules/database/outputs.tf

output "connection_info" {
  description = "Database connection information"
  value = {
    cross_account_role_arn = local.cross_account_role_arn
    database_endpoint      = local.cluster_endpoint
    database_port          = local.cluster_port
    database_name          = var.database_name
    database_user          = var.database_user
    region                 = var.region
    external_id            = var.chimera_external_id
  }
  sensitive = false
}

output "connection_script" {
  description = "Shell script for connecting to the database"
  value = templatefile("${path.module}/templates/connect_to_chimera.sh.tpl", {
    cross_account_role_arn = local.cross_account_role_arn
    external_id            = var.chimera_external_id
    region                 = var.region
    database_endpoint      = local.cluster_endpoint
    database_port          = local.cluster_port
    database_name          = var.database_name
    database_user          = var.database_user
  })
}

output "python_connection_code" {
  description = "Python code for database connection"
  value = templatefile("${path.module}/templates/chimera_db_connection.py.tpl", {
    cross_account_role_arn = local.cross_account_role_arn
    external_id            = var.chimera_external_id
    region                 = var.region
    database_endpoint      = local.cluster_endpoint
    database_port          = local.cluster_port
    database_name          = var.database_name
    database_user          = var.database_user
  })
}
