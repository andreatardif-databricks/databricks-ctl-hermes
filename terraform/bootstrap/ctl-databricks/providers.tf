provider "aws" {
  #profile = var.aws_profile
  region  = var.aws_region
}

# Data sources for current AWS context
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}
