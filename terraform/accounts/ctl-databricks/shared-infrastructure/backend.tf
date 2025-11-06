# terraform/accounts/ctl-databricks/shared-infrastructure/backend.tf

terraform {
  backend "s3" {
    bucket  = "hermes-ctl-databricks-terraform-state"
    key     = "accounts/ctl-databricks/shared-infrastructure/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
  }
}
