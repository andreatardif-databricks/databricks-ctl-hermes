# Redpanda Preprod Infrastructure

This directory contains Terraform configurations for the Redpanda preprod environment, organized to support multiple pipelines sharing a single cluster. The infrastructure deploys Redpanda Cloud BYOC (Bring Your Own Cloud) in AWS to support Change Data Capture (CDC) pipelines that stream data from PostgreSQL databases to Amazon S3 using Redpanda Connect.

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

## Architecture Overview

### Infrastructure Diagram

```
┌─────────────────────────────────────────────────────────────────────────┐
│                           AWS Account (preprod)                          │
│                                                                           │
│  ┌─────────────────────────────────────────────────────────────────┐   │
│  │                    VPC (10.60.0.0/16)                            │   │
│  │                                                                   │   │
│  │  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐          │   │
│  │  │ Public Subnet│  │ Public Subnet│  │ Public Subnet│          │   │
│  │  │  10.60.1.0/24│  │  10.60.2.0/24│  │  10.60.3.0/24│          │   │
│  │  │  (us-east-1a)│  │  (us-east-1b)│  │  (us-east-1c)│          │   │
│  │  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘          │   │
│  │         │                  │                  │                  │   │
│  │    ┌────▼────┐        ┌───▼─────┐      ┌────▼────┐             │   │
│  │    │ NAT GW 1│        │ NAT GW 2│      │ NAT GW 3│             │   │
│  │    └────┬────┘        └───┬─────┘      └────┬────┘             │   │
│  │         │                  │                  │                  │   │
│  │  ┌──────▼──────┐  ┌───────▼──────┐  ┌────────▼─────┐          │   │
│  │  │Private Subnet│  │Private Subnet│  │Private Subnet│          │   │
│  │  │ 10.60.11.0/24│  │ 10.60.12.0/24│  │ 10.60.13.0/24│          │   │
│  │  │  (us-east-1a)│  │  (us-east-1b)│  │  (us-east-1c)│          │   │
│  │  │              │  │              │  │              │          │   │
│  │  │ ┌──────────┐ │  │ ┌──────────┐ │  │ ┌──────────┐ │          │   │
│  │  │ │ Redpanda │ │  │ │ Redpanda │ │  │ │ Redpanda │ │          │   │
│  │  │ │  Cluster │ │  │ │  Cluster │ │  │ │  Cluster │ │          │   │
│  │  │ │   Nodes  │ │  │ │   Nodes  │ │  │ │   Nodes  │ │          │   │
│  │  │ └──────────┘ │  │ └──────────┘ │  │ └──────────┘ │          │   │
│  │  └──────────────┘  └──────────────┘  └──────────────┘          │   │
│  │                                                                   │   │
│  │  ┌─────────────────────────────────────────────────────────┐    │   │
│  │  │              VPC Endpoints (Interface)                   │    │   │
│  │  │  • com.amazonaws.us-east-1.ec2                          │    │   │
│  │  │  • com.amazonaws.us-east-1.ec2messages                  │    │   │
│  │  │  • com.amazonaws.us-east-1.ssm                          │    │   │
│  │  │  • com.amazonaws.us-east-1.ssmmessages                  │    │   │
│  │  │  • com.amazonaws.us-east-1.secretsmanager               │    │   │
│  │  │  • com.amazonaws.us-east-1.sts                          │    │   │
│  │  └─────────────────────────────────────────────────────────┘    │   │
│  │                                                                   │   │
│  │  ┌─────────────────────────────────────────────────────────┐    │   │
│  │  │              VPC Endpoint (Gateway)                      │    │   │
│  │  │  • com.amazonaws.us-east-1.s3                           │    │   │
│  │  └─────────────────────────────────────────────────────────┘    │   │
│  │                                                                   │   │
│  │         ┌──────────────┐                                         │   │
│  │         │Internet      │                                         │   │
│  │         │Gateway       │                                         │   │
│  │         └──────────────┘                                         │   │
│  └─────────────────────────────────────────────────────────────────┘   │
│                                                                           │
│  ┌─────────────────────────────────────────────────────────────────┐   │
│  │                    Supporting Resources                          │   │
│  │                                                                   │   │
│  │  ┌─────────────────────────────────────────────────┐            │   │
│  │  │ S3 Bucket: hermes-preprod-redpanda-management   │            │   │
│  │  │ • Versioning Enabled                             │            │   │
│  │  │ • Encryption: AES256                             │            │   │
│  │  │ • Purpose: Redpanda BYOC cluster state           │            │   │
│  │  └─────────────────────────────────────────────────┘            │   │
│  │                                                                   │   │
│  │  ┌─────────────────────────────────────────────────┐            │   │
│  │  │ DynamoDB: hermes-preprod-redpanda-cluster-state │            │   │
│  │  │ • Billing Mode: PAY_PER_REQUEST                  │            │   │
│  │  │ • Hash Key: id                                   │            │   │
│  │  │ • Purpose: Cluster state tracking                │            │   │
│  │  └─────────────────────────────────────────────────┘            │   │
│  └─────────────────────────────────────────────────────────────────┘   │
│                                                                           │
└─────────────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────────────┐
│                        Redpanda Cloud (SaaS)                             │
│  ┌─────────────────────────────────────────────────────────────────┐   │
│  │  Redpanda Control Plane                                          │   │
│  │  • Cluster Management API                                        │   │
│  │  • Network Management                                            │   │
│  │  • Resource Group Management                                     │   │
│  └─────────────────────────────────────────────────────────────────┘   │
└─────────────────────────────────────────────────────────────────────────┘
```

### Data Flow Diagram

```
┌──────────────┐         ┌─────────────────┐         ┌──────────────┐
│  PostgreSQL  │────────▶│ Redpanda Connect│────────▶│   S3 Bucket  │
│   Database   │   CDC   │    Pipeline     │  Write  │ (CDC Output) │
│              │         │                 │         │              │
└──────────────┘         └─────────────────┘         └──────────────┘
                                  │
                                  │ Credentials via
                                  │ Environment Variables
                                  ▼
                    ┌──────────────────────────┐
                    │  AWS Secrets Manager     │
                    │  • AWS Access Key ID     │
                    │  • AWS Secret Access Key │
                    └──────────────────────────┘
```

### Deployment Architecture

#### Shared Infrastructure (shared-infrastructure/)
- **One Redpanda cluster** serves both dev and stage environments
- **Shared resources**: VPC, Resource Group, Network, Cluster
- **Cost efficient**: Single cluster base cost (~$300/month)
- **Network isolation**: Both dev and stage use the same preprod VPC

#### Per-Environment Resources (dev/, stage/)
Each environment (dev/stage) has:
- **Separate IAM user** with access keys for S3 access
- **Separate S3 bucket**: 
  - Dev: `redpanda-ingest-raw-dev/dev-cdc/`
  - Stage: `redpanda-ingest-raw-stage/stage-cdc/`
- **Separate pipeline configuration** stored in AWS Secrets Manager
- **Independent pipeline** with own configuration

### Environment Data Flow

```
Dev DB → Dev Pipeline → redpanda-ingest-raw-dev/dev-cdc/
                ↓
        Shared Cluster (preprod)
                ↓
Stage DB → Stage Pipeline → redpanda-ingest-raw-stage/stage-cdc/
```

## Components Created

### 1. VPC Infrastructure
- **VPC**: `10.60.0.0/16` CIDR block with DNS support and hostnames enabled
- **Availability Zones**: 3 AZs (us-east-1a, us-east-1b, us-east-1c)
- **Public Subnets**: 3 subnets (`10.60.1.0/24`, `10.60.2.0/24`, `10.60.3.0/24`)
  - Used for NAT Gateways and internet-facing resources
  - Auto-assign public IPs enabled
- **Private Subnets**: 3 subnets (`10.60.11.0/24`, `10.60.12.0/24`, `10.60.13.0/24`)
  - Used for Redpanda cluster nodes
  - No direct internet access

### 2. Network Connectivity
- **Internet Gateway**: Provides internet access to public subnets
- **NAT Gateways**: 3 NAT Gateways (one per AZ) for outbound internet access from private subnets
- **Elastic IPs**: 3 EIPs associated with NAT Gateways
- **Route Tables**:
  - 1 public route table (routes to Internet Gateway)
  - 3 private route tables (routes to respective NAT Gateways)
- **VPC Peering Connections**:
  - Redpanda VPC (10.60.0.0/16) ↔ Chimera Dev VPC (vpc-0c54bfe0171591ec3, 10.23.0.0/16)
    - Creates bidirectional routes in 7 route tables (3 Redpanda + 4 Chimera Dev)
  - Redpanda VPC (10.60.0.0/16) ↔ Chimera Stage VPC (vpc-0ce9dfea631d5e12e, 10.24.0.0/16)
    - Creates bidirectional routes in 7 route tables (3 Redpanda + 4 Chimera Stage)
  - Uses intra-account peering with auto-accept enabled
  - Routes automatically configured via Terraform for database connectivity

### 3. VPC Endpoints (PrivateLink)
Provides private connectivity to AWS services without internet gateway:

**Interface Endpoints** (in private subnets):
- `ec2` - EC2 API access
- `ec2messages` - SSM Session Manager message routing
- `ssm` - Systems Manager API
- `ssmmessages` - Systems Manager Session Manager
- `secretsmanager` - Access to Secrets Manager
- `sts` - Security Token Service (for IAM role assumptions)

**Gateway Endpoint**:
- `s3` - Amazon S3 access (for CDC output)

### 4. State Management
- **DynamoDB Table**: `hermes-preprod-redpanda-cluster-state`
  - Tracks Redpanda cluster state
  - Pay-per-request billing
  - Hash key: `id`

- **S3 Bucket**: `hermes-preprod-redpanda-management`
  - Stores Redpanda BYOC cluster configuration and state
  - Versioning enabled for state recovery
  - Server-side encryption (AES256)

### 5. Security Groups
- **VPC Endpoints Security Group**:
  - Ingress: HTTPS (443) from VPC CIDR (`10.60.0.0/16`)
  - Egress: All traffic (for VPC endpoint communication)

### 6. Redpanda Resources
- **Resource Group**: `chimera-cdc-preprod-rg`
- **Network**: `chimera-cdc-preprod-network`
- **Cluster**: `ctl-chimera-preprod-cluster`
- **Throughput Tier**: `tier-2-aws-v3-arm`
- **Version**: `v25.3.5`
- **Zones**: 3 availability zones (use1-az1, use1-az2, use1-az4)
- **Connection Type**: Private (within VPC)
- **Cluster Type**: BYOC (Bring Your Own Cloud)

## How It Works

### Credential Management

```
┌─────────────────────────────────────────────────────────┐
│ 1. Terraform creates IAM user + access keys             │
│    (in dev/ or stage/ directories)                      │
└─────────────────┬───────────────────────────────────────┘
                  │
                  ▼
┌─────────────────────────────────────────────────────────┐
│ 2. Access keys stored in AWS Secrets Manager            │
│    Path: /redpanda/pipeline/{env}/{pipeline}/s3-creds   │
└─────────────────┬───────────────────────────────────────┘
                  │
                  ▼
┌─────────────────────────────────────────────────────────┐
│ 3. Manual step: Configure environment variables in      │
│    Redpanda Cloud UI for the pipeline:                  │
│    • AWS_ACCESS_KEY_ID                                  │
│    • AWS_SECRET_ACCESS_KEY                              │
└─────────────────┬───────────────────────────────────────┘
                  │
                  ▼
┌─────────────────────────────────────────────────────────┐
│ 4. Redpanda Connect pipeline reads credentials from     │
│    environment variables and writes CDC data to S3      │
└─────────────────────────────────────────────────────────┘
```

**Important Notes**:
- Redpanda Cloud provider does NOT support `redpanda_secret` resource
- Credentials must be manually configured in Redpanda Cloud UI
- IAM user credentials (not IAM roles) are used for S3 access
- Environment variables are injected at pipeline runtime

### Network Flow

1. **Redpanda Cluster Nodes** run in private subnets across 3 AZs
2. **Outbound Internet**: Traffic routes through NAT Gateways in public subnets
3. **AWS Service Access**: Uses VPC Endpoints (PrivateLink) for private connectivity
4. **S3 Write Access**: CDC data written via S3 Gateway Endpoint (no internet required)
5. **Secrets Retrieval**: Pipeline can access Secrets Manager via Interface Endpoint
6. **Database Connectivity**: VPC peering enables direct access to Chimera PostgreSQL databases
   - Redpanda VPC (10.60.0.0/16) ↔ Chimera Dev VPC (10.23.0.0/16)
   - Redpanda VPC (10.60.0.0/16) ↔ Chimera Stage VPC (10.24.0.0/16)
   - Routes automatically configured in private and backend route tables

### High Availability

- **Multi-AZ Deployment**: Resources spread across 3 availability zones
- **Redundant NAT Gateways**: One per AZ to avoid single point of failure
- **Route Table Isolation**: Each private subnet has its own route table
- **Subnet Distribution**: Equal distribution of IP space across AZs

## Prerequisites

1. **AWS Credentials**: Configured via AWS SSO or IAM credentials
2. **Redpanda Cloud API Credentials**: Stored in AWS Secrets Manager at `redpanda/cloud/api-credentials`
3. **Terraform/OpenTofu**: Version 1.0 or higher
4. **Spacelift**: For CI/CD deployment (optional)

## Configuration

### Redpanda API Credentials
Create AWS Secrets Manager secret with Redpanda Cloud API credentials:

```bash
aws secretsmanager create-secret \
  --name redpanda/cloud/api-credentials \
  --secret-string '{"REDPANDA_CLIENT_ID":"rpk_xxx","REDPANDA_CLIENT_SECRET":"secret_xxx"}'
```

### S3 Buckets
You need to manually create the S3 buckets (if they don't exist):

```bash
aws s3 mb s3://redpanda-ingest-raw-dev
aws s3 mb s3://redpanda-ingest-raw-stage
```

### Database Configuration
Update `postgres_dsn` in each environment's `terraform.tfvars`:
- Dev: Points to chimera-dev database
- Stage: Points to chimera-stage database

### VPC Peering Configuration
VPC peering is configured between Redpanda VPC and Chimera VPCs using a hybrid approach:

**Explicit VPC Configuration** (required in terraform.tfvars):
- Chimera Dev VPC ID: `vpc-0c54bfe0171591ec3`
- Chimera Dev VPC CIDR: `10.23.0.0/16`
- Chimera Stage VPC ID: `vpc-0ce9dfea631d5e12e`
- Chimera Stage VPC CIDR: `10.24.0.0/16`

Note: VPC IDs are explicitly required because multiple VPCs in the preprod account share the same CIDR blocks.

**Automatic Route Table Discovery**:
- Route tables are automatically identified using AWS data sources
- Tag filters: `*private*` and `*backend*` patterns
- Terraform queries AWS at apply time to discover current route table IDs

**Network Details**:
- Redpanda VPC: `10.60.0.0/16` (created by Terraform)
- Chimera Dev VPC: `vpc-0c54bfe0171591ec3` with CIDR `10.23.0.0/16` (2 active RDS instances)
- Chimera Stage VPC: `vpc-0ce9dfea631d5e12e` with CIDR `10.24.0.0/16` (2 active RDS instances)
- Peering Type: Intra-account (same AWS account, auto-accept enabled)

**Route Configuration**:
Terraform plan creates 14 route resources:
- **Redpanda → Chimera Dev**: 3 routes (one per Redpanda private route table) to 10.23.0.0/16
- **Chimera Dev → Redpanda**: 4 routes (in Chimera Dev private/backend route tables) to 10.60.0.0/16
- **Redpanda → Chimera Stage**: 3 routes (one per Redpanda private route table) to 10.24.0.0/16
- **Chimera Stage → Redpanda**: 4 routes (in Chimera Stage private/backend route tables) to 10.60.0.0/16

**How It Works**:
1. VPC IDs are provided explicitly in terraform.tfvars (avoids CIDR ambiguity)
2. VPC peering connections are created with auto-accept enabled
3. Route table data sources query AWS to find current route tables by VPC ID and tag filters
4. Routes are automatically added to all discovered route tables
5. Database connectivity is established for CDC pipelines

No manual route configuration required - routes are managed entirely by Terraform.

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
tofu plan  # Expected: 61 resources to add
tofu apply
```

This creates:
- **VPC Infrastructure** (10.60.0.0/16):
  - 1 VPC with DNS support enabled
  - 6 subnets (3 public + 3 private across 3 AZs)
  - 1 Internet Gateway
  - 3 NAT Gateways with Elastic IPs
  - 4 route tables (1 public + 3 private)
  - 7 VPC Endpoints (6 Interface + 1 Gateway for S3)
- **VPC Peering**:
  - 2 VPC peering connections (to Chimera Dev and Stage)
  - 2 VPC peering accepters
  - 14 routes across Redpanda and Chimera route tables
- **Redpanda Resources**:
  - 1 Resource Group
  - 1 Network (BYOC configuration)
  - 1 Cluster (tier-2-aws-v3-arm, Redpanda v25.3.5)
- **State Management**:
  - 1 DynamoDB table for cluster state
  - 1 S3 bucket with versioning and encryption
- **Outputs**: `redpanda_cluster_id`, `redpanda_cluster_api_url`, `redpanda_kafka_brokers`, VPC configuration, etc.

Total resources created: **61 resources**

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
- AWS Secrets Manager secret with IAM access keys
- Redpanda pipeline: `chimera-cdc-dev-pipeline`

**Post-deployment manual step**:
- Log into Redpanda Cloud UI
- Configure environment variables for dev pipeline:
  - `AWS_ACCESS_KEY_ID`: From Secrets Manager
  - `AWS_SECRET_ACCESS_KEY`: From Secrets Manager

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
- AWS Secrets Manager secret with IAM access keys
- Redpanda pipeline: `chimera-cdc-stage-pipeline`

**Post-deployment manual step**:
- Log into Redpanda Cloud UI
- Configure environment variables for stage pipeline:
  - `AWS_ACCESS_KEY_ID`: From Secrets Manager
  - `AWS_SECRET_ACCESS_KEY`: From Secrets Manager

### 4. Test Pipeline

- Verify CDC data flowing from PostgreSQL to S3
- Monitor pipeline status in Redpanda Cloud UI
- Check S3 buckets for output files

## Variables

### Shared Infrastructure Variables

See [shared-infrastructure/redpanda_variables.tf](./shared-infrastructure/redpanda_variables.tf) for all configurable variables:

| Variable | Description | Default |
|----------|-------------|---------|
| `redpanda_resource_group_name` | Redpanda resource group name | `hermes-preprod-redpanda` |
| `redpanda_network_name` | Redpanda network name | `hermes-preprod-network` |
| `redpanda_cluster_name` | Redpanda cluster name | `hermes-preprod-cluster` |
| `redpanda_throughput_tier` | Cluster throughput tier | `tier-1-aws-v2-arm` |
| `redpanda_zones` | List of availability zones | `["use1-az1", "use1-az2", "use1-az3"]` |
| `redpanda_version` | Redpanda version | `v24.2` |
| `redpanda_allow_deletion` | Allow cluster deletion | `false` |

### Environment-Specific Variables

Each environment (dev/stage) configures:
- `postgres_dsn`: PostgreSQL connection string
- `redpanda_s3_bucket`: S3 bucket for CDC output
- `redpanda_s3_prefix`: S3 prefix/path
- `redpanda_pipeline_name`: Pipeline identifier

## Outputs

### Shared Infrastructure Outputs

After deployment, the following outputs are available:

- `redpanda_vpc_config`: VPC configuration including:
  - VPC ID
  - Private subnet IDs
  - Route table IDs
  - CIDR block
- `redpanda_cluster_id`: Redpanda cluster ID
- `redpanda_cluster_api_url`: Redpanda cluster API URL
- `redpanda_resource_group_id`: Resource group ID
- `redpanda_network_id`: Network ID

These outputs are consumed by pipeline environments (dev, stage) via remote state.

### Environment Outputs

Each environment outputs:
- `iam_user_name`: IAM user name
- `iam_user_arn`: IAM user ARN
- `aws_secrets_manager_paths`: Paths to stored credentials
- `redpanda_pipeline_id`: Pipeline ID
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

✅ **Cost Efficient**: Single cluster shared by dev and stage (~$300/month base cost)  
✅ **Environment Isolation**: Separate IAM users, S3 buckets, and credentials per environment  
✅ **Independent Deployments**: Update dev pipeline without affecting stage  
✅ **Clear Separation**: Shared vs environment-specific resources  
✅ **Scalable**: Easy to add more environments (e.g., qa, perf)  
✅ **High Availability**: Multi-AZ deployment with redundant NAT Gateways  
✅ **Secure**: Private subnets, VPC endpoints, encryption at rest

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

### Authentication Error with Redpanda API

**Error**: `failed to authenticate with Redpanda API: 401 Unauthorized`

**Solution**:
1. Verify Redpanda API credentials in AWS Secrets Manager:
   ```bash
   aws secretsmanager get-secret-value --secret-id redpanda/cloud/api-credentials
   ```
2. Ensure credentials have not expired
3. Check that credentials have correct permissions in Redpanda Cloud

### VPC Endpoint Connection Issues

**Issue**: Cannot connect to AWS services from private subnets

**Solution**:
1. Verify VPC endpoints are in "available" state
2. Check security group allows HTTPS (443) from VPC CIDR
3. Ensure DNS resolution is enabled on VPC endpoints
4. Verify route tables are correctly associated with subnets

### S3 Access Denied

**Issue**: Pipeline cannot write to S3 bucket

**Solution**:
1. Verify IAM user credentials in Secrets Manager
2. Check IAM policy includes S3 PutObject permission
3. Confirm environment variables are set in Redpanda Cloud UI
4. Test credentials manually using AWS CLI:
   ```bash
   export AWS_ACCESS_KEY_ID=$(aws secretsmanager get-secret-value --secret-id /redpanda/pipeline/dev/chimera-cdc/s3-creds --query SecretString --output text | jq -r .AWS_ACCESS_KEY_ID)
   export AWS_SECRET_ACCESS_KEY=$(aws secretsmanager get-secret-value --secret-id /redpanda/pipeline/dev/chimera-cdc/s3-creds --query SecretString --output text | jq -r .AWS_SECRET_ACCESS_KEY)
   aws s3 ls s3://redpanda-ingest-raw-dev/
   ```

### Pipeline Not Running

**Issue**: Pipeline created but not processing data

**Solution**:
1. Check pipeline status in Redpanda Cloud UI
2. Verify environment variables are configured
3. Check PostgreSQL connection from Redpanda cluster
4. Review pipeline logs in Redpanda Cloud UI
5. Verify database credentials and connection string

### Cluster Connection Issues

**Solution**:
Verify shared infrastructure is deployed:
```bash
cd shared-infrastructure
tofu output redpanda_cluster_id
tofu output redpanda_cluster_api_url
```

## Tags

All resources are tagged with:
- `Project`: hermes
- `Component`: redpanda-cdc or convosim-api
- `Environment`: preprod
- `ManagedBy`: terraform
- `Purpose`: Specific purpose (e.g., byoc-vpc, byoc-cluster-state)

## Security Considerations

1. **Private Subnets**: Redpanda cluster nodes have no direct internet access
2. **VPC Endpoints**: AWS service communication stays within AWS network
3. **Encryption**: S3 bucket uses server-side encryption (AES256)
4. **Secrets Management**: Credentials stored in AWS Secrets Manager, not in code
5. **IAM Least Privilege**: IAM users have minimal permissions (S3 access only)
6. **Network Isolation**: VPC CIDR isolated from other networks
7. **Multi-AZ**: High availability across availability zones

## Cost Optimization

- **NAT Gateways**: Most expensive component (~$100/month per gateway = $300/month total)
- **VPC Endpoints**: Interface endpoints cost ~$7/month each (~$42/month total)
- **Redpanda Cluster**: Base tier cost ~$300/month
- **DynamoDB**: Pay-per-request mode only charges for actual usage
- **S3**: Standard storage class for management bucket
- **Total Estimated Cost**: ~$650-700/month for entire preprod infrastructure

## Maintenance

### Updating Redpanda Version

1. Update `redpanda_version` variable in [shared-infrastructure/redpanda_variables.tf](./shared-infrastructure/redpanda_variables.tf)
2. Run `tofu plan` to preview changes
3. Apply changes during maintenance window
4. Monitor cluster health after upgrade

### Scaling Cluster

1. Adjust `redpanda_throughput_tier` variable in [shared-infrastructure/redpanda_variables.tf](./shared-infrastructure/redpanda_variables.tf)
2. Apply changes via Terraform
3. Redpanda handles node redistribution automatically

### Adding New Environment

1. Copy `dev/` directory to new environment name (e.g., `qa/`)
2. Update `terraform.tfvars` with environment-specific values
3. Update S3 bucket names and prefixes
4. Deploy using same process as dev/stage

## References

- [Redpanda Cloud BYOC Documentation](https://docs.redpanda.com/cloud/byoc/)
- [Redpanda Terraform Provider](https://registry.terraform.io/providers/redpanda-data/redpanda/latest/docs)
- [Redpanda Connect Documentation](https://docs.redpanda.com/redpanda-connect/)
- [AWS VPC Best Practices](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-best-practices.html)
- [Terraform Remote State](https://www.terraform.io/docs/language/state/remote-state-data.html)
