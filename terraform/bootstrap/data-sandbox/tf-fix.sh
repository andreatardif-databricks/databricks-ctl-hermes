#!/bin/bash

# This script uses tofu (an open-source fork of Terraform) to import existing AWS resources into Terraform state.

tofu import aws_s3_bucket.terraform_state hermes-data-sandbox-terraform-state

# Import the DynamoDB table
tofu import aws_dynamodb_table.terraform_locks hermes-data-sandbox-terraform-locks

# Import the IAM role
tofu import aws_iam_role.terraform_deploy hermes-data-sandbox-terraform-deploy

# Import the IAM role policy
tofu import aws_iam_role_policy.terraform_deploy_custom hermes-data-sandbox-terraform-deploy:hermes-data-sandbox-terraform-deploy-policy

# Import S3 bucket configurations
tofu import aws_s3_bucket_versioning.terraform_state hermes-data-sandbox-terraform-state
tofu import aws_s3_bucket_server_side_encryption_configuration.terraform_state hermes-data-sandbox-terraform-state
tofu import aws_s3_bucket_public_access_block.terraform_state hermes-data-sandbox-terraform-state

# Import lifecycle configuration (if it exists)
tofu import aws_s3_bucket_lifecycle_configuration.terraform_state[0] hermes-data-sandbox-terraform-state

# After importing, run plan to see if everything matches
tofu plan