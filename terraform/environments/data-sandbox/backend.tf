terraform {
  backend "s3" {
    bucket         = "hermes-data-sandbox-terraform-state"
    key            = "data-sandbox/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "hermes-data-sandbox-terraform-locks"
    role_arn       = "arn:aws:iam::851725615284:role/hermes-data-sandbox-terraform-deploy"
  }
}