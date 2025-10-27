terraform {
  backend "s3" {
    bucket         = "hermes-ctl-databricks-terraform-state"
    key            = "bootstrap/ctl-dev-github-actions/service-principal/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "hermes-ctl-databricks-terraform-locks"
  }
}
