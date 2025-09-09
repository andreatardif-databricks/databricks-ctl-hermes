provider "aws" {
  region = var.aws_region
  
  assume_role {
    role_arn = "arn:aws:iam::851725615284:role/hermes-data-sandbox-terraform-deploy"
  }
  
  default_tags {
    tags = var.common_tags
  }
}