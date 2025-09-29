# Chimera Cross-Account Database Access - Terraform Infrastructure

This implementation provides Terraform infrastructure for secure cross-account access to the Chimera database from the data-sandbox AWS account.

## Architecture Overview

- **Cross-Account IAM Role**: Allows secure access from data-sandbox to Chimera database
- **VPC and Networking**: Private networking setup for database connectivity  
- **Security Groups**: Controlled access to database resources
- **OIDC Provider**: GitHub Actions integration for CI/CD deployments

## Terraform Modules

### Core Infrastructure
- `iam/`: Cross-account roles and policies
- `vpc/`: Virtual Private Cloud and networking
- `database/`: Database connection configuration
- `storage/`: S3 buckets and data storage
- `privatelink/`: VPC endpoints for secure connectivity
- `oidc/`: GitHub OIDC provider for CI/CD

## Deployment

1. **Bootstrap**: Initialize S3 backend and IAM roles
   ```bash
   cd terraform/bootstrap/data-sandbox
   terraform init
   terraform apply
   ```

2. **Main Infrastructure**: Deploy the core components
   ```bash
   cd terraform/accounts/data-sandbox  
   terraform init
   terraform apply
   ```

## What's Included

✅ **Cross-account IAM roles and policies**  
✅ **VPC and networking infrastructure**  
✅ **Database connectivity setup**  
✅ **S3 storage configuration**  
✅ **Security groups and access controls**  
✅ **GitHub OIDC for CI/CD**  

## What's NOT Included

❌ Lambda functions (will be implemented separately)  
❌ Testing scripts (will be provided in future PR)  
❌ Detailed operational guides (coming soon)  

This focused implementation provides the foundational infrastructure needed for cross-account database access, with additional components to be added in subsequent PRs.
