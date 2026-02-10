# Redpanda CDC Infrastructure - Shared Infrastructure

## Overview

This Terraform configuration deploys the shared infrastructure for Redpanda Cloud BYOC (Bring Your Own Cloud) in AWS. The infrastructure supports Change Data Capture (CDC) pipelines that stream data from PostgreSQL databases to Amazon S3 using Redpanda Connect.

## Architecture Diagram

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

## Data Flow Diagram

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

## How It Works

### Deployment Architecture

1. **Shared Infrastructure** (this directory)
   - Creates the VPC, networking, and foundational AWS resources
   - Managed independently from pipeline deployments
   - Outputs VPC ID, subnet IDs, and other resource identifiers

2. **Pipeline Environments** (`dev/`, `stage/`)
   - Deploy Redpanda Connect pipelines using shared infrastructure
   - Create IAM users with S3 access permissions
   - Store IAM credentials in AWS Secrets Manager
   - Configure pipeline-specific resources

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

## Deployment Order

1. **Deploy Shared Infrastructure** (this directory)
   ```bash
   cd terraform/accounts/preprod/shared-infrastructure
   tofu init
   tofu plan
   tofu apply
   ```

2. **Deploy Pipeline Environments** (dev, stage)
   ```bash
   cd terraform/accounts/preprod/dev
   tofu init
   tofu plan
   tofu apply
   ```

3. **Configure Redpanda Cloud**
   - Log into Redpanda Cloud console
   - Navigate to pipeline configuration
   - Add environment variables:
     - `AWS_ACCESS_KEY_ID`: From Secrets Manager
     - `AWS_SECRET_ACCESS_KEY`: From Secrets Manager

4. **Test Pipeline**
   - Verify CDC data flowing from PostgreSQL to S3
   - Monitor pipeline status in Redpanda Cloud UI
   - Check S3 bucket for output files

## Variables

See [redpanda_variables.tf](./redpanda_variables.tf) for all configurable variables:

| Variable | Description | Default |
|----------|-------------|---------|
| `redpanda_resource_group_name` | Redpanda resource group name | `hermes-preprod-redpanda` |
| `redpanda_network_name` | Redpanda network name | `hermes-preprod-network` |
| `redpanda_cluster_name` | Redpanda cluster name | `hermes-preprod-cluster` |
| `redpanda_throughput_tier` | Cluster throughput tier | `tier-1-aws-v2-arm` |
| `redpanda_zones` | List of availability zones | `["use1-az1", "use1-az2", "use1-az3"]` |
| `redpanda_version` | Redpanda version | `v24.2` |
| `redpanda_allow_deletion` | Allow cluster deletion | `false` |

## Outputs

After deployment, the following outputs are available:

- `redpanda_vpc_config`: VPC configuration including:
  - VPC ID
  - Private subnet IDs
  - Route table IDs
  - CIDR block

These outputs are consumed by pipeline environments (dev, stage) via remote state.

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
4. Test credentials manually using AWS CLI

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

## Cost Optimization

- **NAT Gateways**: Most expensive component (~$100/month per gateway)
- **VPC Endpoints**: Interface endpoints cost ~$7/month each
- **DynamoDB**: Pay-per-request mode only charges for actual usage
- **S3**: Standard storage class for management bucket

## Maintenance

### Updating Redpanda Version

1. Update `redpanda_version` variable
2. Run `tofu plan` to preview changes
3. Apply changes during maintenance window
4. Monitor cluster health after upgrade

### Scaling Cluster

1. Adjust `redpanda_throughput_tier` variable
2. Apply changes via Terraform
3. Redpanda handles node redistribution automatically

## References

- [Redpanda Cloud BYOC Documentation](https://docs.redpanda.com/cloud/byoc/)
- [Redpanda Terraform Provider](https://registry.terraform.io/providers/redpanda-data/redpanda/latest/docs)
- [Redpanda Connect Documentation](https://docs.redpanda.com/redpanda-connect/)
- [AWS VPC Best Practices](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-best-practices.html)
