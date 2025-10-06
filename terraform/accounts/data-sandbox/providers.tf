provider "aws" {
  region = var.aws_region

  # For local development: use developer read-only role for planning
  # For Spacelift: AWS integration will override with spacelift-deploy role
  assume_role {
    role_arn = var.terraform_role_arn
  }

  default_tags {
    tags = var.common_tags
  }
}