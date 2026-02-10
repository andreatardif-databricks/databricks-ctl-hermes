# Redpanda Preprod Infrastructure

This directory contains Terraform configurations for the Redpanda preprod environment, organized to support multiple pipelines sharing a single cluster.

## Directory Structure

```
preprod/
├── shared-infrastructure/    # Shared cluster resources (deploy ONCE)
│   ├── providers.tf
│   ├── redpanda.tf          # VPC, Resource Group, Network, Cluster
│   ├── redpanda_vpc_config.tf
│   ├── redpanda_variables.tf
│   ├── redpanda_outputs.tf   # Exports cluster_id, cluster_api_url, etc.
│   └── terraform.tfvars
│
├── dev/                      # Dev environment pipeline
│   ├── providers.tf
│   ├── data.tf              # Reads shared-infrastructure outputs
│   ├── variables.tf
│   ├── redpanda_pipeline.tf  # Pipeline + IAM user + secrets
│   ├── outputs.tf
│   ├── terraform.tfvars
│   └── templates/
│       └── postgres_cdc_to_s3.yaml
│
└── stage/                    # Stage environment pipeline
    ├── providers.tf
    ├── data.tf              # Reads shared-infrastructure outputs
    ├── variables.tf
    ├── redpanda_pipeline.tf  # Pipeline + IAM user + secrets
    ├── outputs.tf
    ├── terraform.tfvars
    └── templates/
        └── postgres_cdc_to_s3.yaml
```

## Architecture

### Shared Infrastructure
- **One Redpanda cluster** serves both dev and stage environments
- **Shared resources**: VPC, Resource Group, Network, Cluster
- **Cost efficient**: Single cluster base cost (~$300/month)
- **Network isolation**: Both dev and stage use the same preprod VPC

### Per-Environment Resources
Each environment (dev/stage) has:
- **Separate IAM user** with access keys for S3 access
- **Separate S3 bucket**: 
  - Dev: `redpanda-ingest-raw-dev/dev-cdc/`
  - Stage: `redpanda-ingest-raw-stage/stage-cdc/`
- **Separate Redpanda secrets** stored in cluster Secrets Store
- **Independent pipeline** with own configuration

### Data Flow

```
Dev DB → Dev Pipeline → redpanda-ingest-raw-dev/dev-cdc/
                ↓
        Shared Cluster (preprod)
                ↓
Stage DB → Stage Pipeline → redpanda-ingest-raw-stage/stage-cdc/
```

## Deployment Order

### 1. Deploy Shared Infrastructure (ONCE)

```bash
cd shared-infrastructure
tofu init
tofu plan
tofu apply
```

This creates:
- VPC (10.60.0.0/16)
- Redpanda Resource Group
- Redpanda Network
- Redpanda Cluster
- Outputs: `redpanda_cluster_id`, `redpanda_cluster_api_url`, etc.

### 2. Deploy Dev Pipeline

```bash
cd ../dev
tofu init
tofu plan
tofu apply
```

This creates:
- IAM user `redpanda-s3-pipeline-dev`
- IAM policy for S3 access to `redpanda-ingest-raw-dev`
- Redpanda secrets: `AWS_ACCESS_KEY_ID_DEV`, `AWS_SECRET_ACCESS_KEY_DEV`
- Redpanda pipeline: `chimera-cdc-dev-pipeline`

### 3. Deploy Stage Pipeline

```bash
cd ../stage
tofu init
tofu plan
tofu apply
```

This creates:
- IAM user `redpanda-s3-pipeline-stage`
- IAM policy for S3 access to `redpanda-ingest-raw-stage`
- Redpanda secrets: `AWS_ACCESS_KEY_ID_STAGE`, `AWS_SECRET_ACCESS_KEY_STAGE`
- Redpanda pipeline: `chimera-cdc-stage-pipeline`

## Configuration

### S3 Buckets
You need to manually create the S3 buckets:

```bash
aws s3 mb s3://redpanda-ingest-raw-dev
aws s3 mb s3://redpanda-ingest-raw-stage
```

### Redpanda API Credentials
Create AWS Secrets Manager secret with Redpanda Cloud API credentials:

```bash
aws secretsmanager create-secret \
  --name redpanda/cloud/api-credentials \
  --secret-string '{"REDPANDA_CLIENT_ID":"rpk_xxx","REDPANDA_CLIENT_SECRET":"secret_xxx"}'
```

### Database Configuration
Update `postgres_dsn` in each environment's `terraform.tfvars`:
- Dev: Points to chimera-dev database
- Stage: Points to chimera-stage database

## Benefits of This Structure

✅ **Cost Efficient**: Single cluster shared by dev and stage
✅ **Environment Isolation**: Separate IAM users, S3 buckets, and secrets per environment
✅ **Independent Deployments**: Update dev pipeline without affecting stage
✅ **Clear Separation**: Shared vs environment-specific resources
✅ **Scalable**: Easy to add more environments (e.g., qa, perf)

## Managing the Infrastructure

### Update Shared Infrastructure
Only needed for cluster configuration changes (rare):

```bash
cd shared-infrastructure
tofu plan
tofu apply
```

### Update Dev Pipeline
Changes to dev pipeline config, tables, or S3 settings:

```bash
cd dev
tofu plan
tofu apply
```

### Update Stage Pipeline
Changes to stage pipeline config, tables, or S3 settings:

```bash
cd stage
tofu plan
tofu apply
```

## State Management

Each directory has its own Terraform state file:
- `shared-infrastructure`: `accounts/preprod/shared-infrastructure/terraform.tfstate`
- `dev`: `accounts/preprod/dev/terraform.tfstate`
- `stage`: `accounts/preprod/stage/terraform.tfstate`

Dev and stage read shared-infrastructure outputs via `terraform_remote_state` data source.

## Troubleshooting

### Pipeline not finding secrets
Check that secrets are created in Redpanda Secrets Store:
```bash
cd dev  # or stage
tofu output redpanda_secret_names
```

### IAM access issues
Check IAM user and policy:
```bash
cd dev  # or stage
tofu output iam_user_name
aws iam get-user --user-name $(tofu output -raw iam_user_name)
```

### Cluster connection issues
Verify shared infrastructure is deployed:
```bash
cd shared-infrastructure
tofu output redpanda_cluster_id
tofu output redpanda_cluster_api_url
```
