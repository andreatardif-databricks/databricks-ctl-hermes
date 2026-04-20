# ==============================================================================
# REDPANDA PIPELINES - Synthetic data insert (one per table)
# ==============================================================================
# Uses generate input to produce synthetic rows and sql_insert to write them
# to platformdb-test Aurora MySQL.
#
# Authentication: mysql_native_password (sql_insert does not support IAM auth).
# DSN is stored in Secrets Manager and manually synced to Redpanda secret store.
#
# Adding a table to var.synthetic_tables automatically creates a new pipeline.

locals {
  # Bloblang mapping per table — uuid/timestamp/enum handled per column type
  synthetic_columns_mappings = {
    for table, config in var.synthetic_tables :
    table => join("\n      ", [
      for col in config.columns :
      col.type == "uuid" ? "root.${col.name} = uuid_v4()" :
      col.type == "timestamp" ? "root.${col.name} = now()" :
      col.type == "int" ? "root.${col.name} = random_int(min: ${try(col.values[0], "1")}, max: ${try(col.values[1], "10000")})" :
      col.type == "raw" ? "root.${col.name} = ${try(col.values[0], "null")}" :
      "root.${col.name} = [\"${join("\", \"", col.values)}\"].index(random_int(min: 0, max: ${length(col.values) - 1}))"
    ])
  }

  # Column name lists per table (order preserved for sql_insert alignment)
  synthetic_columns_names = {
    for table, config in var.synthetic_tables :
    table => [for col in config.columns : col.name]
  }

  # args_mapping per table: this.col1, this.col2, ...
  synthetic_args_lists = {
    for table, config in var.synthetic_tables :
    table => join(", ", [for col in config.columns : "this.${col.name}"])
  }
}

module "redpanda_synthetic_insert_pipeline" {
  source   = "../../../modules/orchestration/redpanda/pipeline"
  for_each = var.synthetic_tables

  display_name    = "${local.pipeline_name_prefix}-synthetic-${each.key}"
  description     = "Synthetic data insert pipeline for ${var.mysql_database}.${each.key}"
  cluster_api_url = local.redpanda_cluster_api_url
  state           = var.redpanda_pipeline_state
  allow_deletion  = var.redpanda_allow_deletion

  config_yaml = templatefile("${path.module}/../../../modules/orchestration/redpanda/templates/mysql_synthetic_insert.yaml", {
    mysql_dsn_secret_ref = format("$${secrets.%s}", var.synthetic_dsn_secret_name)
    table_name           = "${var.mysql_database}.${each.key}"
    insert_interval      = var.synthetic_insert_interval
    insert_batch_size    = var.synthetic_insert_batch_size
    insert_count         = var.synthetic_insert_count
    columns_mapping      = local.synthetic_columns_mappings[each.key]
    columns_json         = jsonencode(local.synthetic_columns_names[each.key])
    args_list            = local.synthetic_args_lists[each.key]
  })

  resources = {
    memory_shares = var.redpanda_pipeline_memory
    cpu_shares    = var.redpanda_pipeline_cpu
  }

  tags = merge(var.common_tags, {
    Source      = "generate"
    Destination = "mysql-platformdb-test"
    Pipeline    = "synthetic"
    Table       = each.key
  })

  timeouts = {
    create = "10m"
    update = "10m"
    delete = "5m"
  }
}
