# Research & Impact Workspace Backup

S3 bucket for weekly automated backups of the Research & Impact team's Databricks workspace.

## Overview

This Terraform configuration provisions an S3 bucket for storing weekly backups of the `/Workspace/Research and Impact` directory in Databricks.

## Resources Created

- **S3 Bucket**: `ctl-databricks-research-impact-backup`
  - Versioning enabled
  - AES256 encryption
  - HTTPS-only access enforced
  - Lifecycle policy: 90 days → Glacier, 365 days → deletion

## Permissions

- **Databricks Instance Profile**: Read/write access for backup jobs
  - Instance Profile: `shared/ctl-datascience-us-east-1-base`
  - IAM Role: `arn:aws:iam::135624721198:role/shared/ctl-datascience-us-east-1-base`

## Backup Process

1. Databricks Job runs weekly (scheduled notebook)
2. Exports notebooks and files from `/Workspace/Research and Impact`
3. Uploads to S3 with timestamp prefix
4. Old backups automatically cleaned up per lifecycle policy

## Usage

```bash
# Initialize
tofu init

# Plan
tofu plan

# Apply
tofu apply
```

## Deployment

Managed via Spacelift stack (to be created separately).
