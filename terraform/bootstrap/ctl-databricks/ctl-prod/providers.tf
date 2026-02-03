provider "databricks" {
  host  = local.databricks_host
  token = local.databricks_token
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.common_tags
  }
}
