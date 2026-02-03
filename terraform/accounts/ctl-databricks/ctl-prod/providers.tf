provider "databricks" {
  host  = jsondecode(data.aws_secretsmanager_secret_version.databricks_config.secret_string).workspace_host
  token = jsondecode(data.aws_secretsmanager_secret_version.databricks_config.secret_string).workspace_token
}

provider "aws" {
  region = var.aws_region
  default_tags {
    tags = var.common_tags
  }
}
