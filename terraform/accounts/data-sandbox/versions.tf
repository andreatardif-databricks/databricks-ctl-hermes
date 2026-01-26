terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    redpanda = {
      source  = "redpanda-data/redpanda"
      version = "~> 1.5.0"
    }
  }

  required_version = ">= 1.0"
}
