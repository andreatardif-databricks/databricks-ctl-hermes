terraform {
  required_version = ">= 1.0"

  required_providers {
    datadog = {
      source  = "DataDog/datadog"
      version = "~> 3.0"
    }
  }

  backend "s3" {
    bucket  = "hermes-shared-infra-terraform-state"
    key     = "datadog/terraform.tfstate"
    region  = "us-east-1"
    encrypt = true
  }
}

# Datadog provider - credentials via TF_VAR_ environment variables
# Set in Spacelift context "datadog-credentials":
#   TF_VAR_datadog_api_key
#   TF_VAR_datadog_app_key
provider "datadog" {
  api_key = var.datadog_api_key
  app_key = var.datadog_app_key
  api_url = "https://api.datadoghq.com/"
}
