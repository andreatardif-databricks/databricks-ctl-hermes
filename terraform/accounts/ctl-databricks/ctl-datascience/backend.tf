# terraform/accounts/ctl-databricks/research-impact-backup/backend.tf

terraform {
  backend "s3" {
    bucket         = "hermes-ctl-databricks-terraform-state"
    key            = "ctl-databricks/research-impact-backup/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    use_lockfile   = true
    dynamodb_table = "terraform-state-lock"
  }
}
