terraform {
  backend "s3" {
    bucket         = "hermes-data-sandbox-terraform-state"
    key            = "data-sandbox/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    use_lockfile   = true  #  this line for native S3 locking - https://opentofu.org/docs/intro/whats-new/#native-s3-state-locking
    role_arn       = "arn:aws:iam::851725615284:role/hermes-data-sandbox-terraform-deploy"
  }
}