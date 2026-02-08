# New VPC Deployment for Redpanda CDC Pipeline

## Overview

This document describes the new Redpanda infrastructure deployment in the `data-sandbox` AWS account using a **newly created VPC** instead of the existing VPC.

**Created Date:** February 7, 2026  
**AWS Account:** data-sandbox (533267194638)  
**AWS Region:** us-east-1

---

## What Was Changed

### Configuration Mode
- **Previous:** Used existing VPC (vpc-0e8a897eeb7fd0142, CIDR: 10.50.0.0/16)
- **Current:** Creating new VPC with CIDR **10.51.0.0/16**
- **Mode Flag:** `redpanda_use_existing_vpc = false`

### Network Architecture

#### New VPC Configuration
```
VPC CIDR: 10.51.0.0/16
├── Public Subnets (for NAT Gateways)
│   ├── 10.51.1.0/24  (us-east-1a)
│   ├── 10.51.2.0/24  (us-east-1b)
│   └── 10.51.3.0/24  (us-east-1c)
└── Private Subnets (for Redpanda resources)
    ├── 10.51.11.0/24 (us-east-1a)
    ├── 10.51.12.0/24 (us-east-1b)
    └── 10.51.13.0/24 (us-east-1c)
```

**Note:** Subnet CIDRs are defined in [redpanda_vpc_config.tf](file:///Users/mchen/hermes/terraform/accounts/data-sandbox/redpanda_vpc_config.tf) with default values that match the VPC CIDR (10.51.0.0/16). You don't need to specify them in `terraform.tfvars` unless you want to customize them.

#### CIDR Selection Rationale
The CIDR block **10.51.0.0/16** was chosen to avoid conflicts with existing networks:
- ✅ **10.0.0.0/16** - Hermes main VPC (vpc-09df9f70e5f2f50f0)
- ✅ **10.23.0.0/16** - Chimera Dev VPC (cross-account via Transit Gateway)
- ✅ **10.50.0.0/16** - Existing Redpanda VPC
- ✅ **10.51.0.0/16** - New Redpanda VPC (this deployment) ⭐

---

## Resources to Be Created

### AWS Infrastructure

#### 1. VPC and Networking
| Resource Type | Name/Description | Configuration |
|--------------|------------------|---------------|
| VPC | `redpanda-new-vpc-{environment}` | CIDR: 10.51.0.0/16 |
| Internet Gateway | `redpanda-igw-{environment}` | Attached to VPC |
| NAT Gateways | 3 NAT Gateways (one per AZ) | In public subnets |
| Elastic IPs | 3 EIPs | For NAT Gateways |
| Public Subnets | 3 subnets across AZs | 10.51.1-3.0/24 |
| Private Subnets | 3 subnets across AZs | 10.51.11-13.0/24 |
| Route Tables | Public + Private route tables | Auto-configured |

#### 2. Transit Gateway Configuration
| Resource | Description |
|----------|-------------|
| Transit Gateway Attachment | Attaches new VPC to tgw-0249a7fee2d516c33 |
| Transit Gateway Routes | Routes to Chimera Dev VPC (10.23.0.0/16) |
| VPC Route Table Updates | Private route tables updated for Chimera access |

#### 3. Security Groups
| Security Group | Purpose | Ingress Rules |
|----------------|---------|---------------|
| Redpanda Brokers SG | Protect Redpanda cluster | Kafka ports, internal traffic |
| Redpanda Connect SG | Protect pipeline instances | PostgreSQL (5432), S3 access |

#### 4. IAM Roles
| Role | Purpose |
|------|---------|
| Redpanda Connect Role | Used by pipeline to access PostgreSQL and S3 |
| Cross-Account Assume Role | Assumes `chimera-dev-cross-account-db-redpanda_cdc_iam` in Chimera account |

---

### Redpanda Cloud Resources

#### 1. Resource Group
```
Name: chimera-cdc-new-vpc-rg
Purpose: Container for all Redpanda resources
```

#### 2. Network
```
Name: chimera-cdc-new-vpc-network
Type: Private network linked to new VPC (10.51.0.0/16)
Region: us-east-1
Availability Zones: us-east-1a, us-east-1b, us-east-1c
```

#### 3. Cluster
```
Name: chimera-cdc-new-vpc-cluster
Version: 25.3.5
Throughput Tier: tier-2-aws-v3-arm
Zones: 3 AZs (us-east-1a/b/c)
Allow Deletion: true (dev environment)
```

#### 4. Redpanda Connect Pipeline
```
Name: chimera-cdc-new-vpc-pipeline
State: stopped (will be started manually after validation)
Source: PostgreSQL CDC from Chimera Dev
Destination: S3 bucket (redpanda-ingest-raw)
```

---

## Data Flow Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│ Chimera Account (533267194638)                                   │
│                                                                   │
│  ┌────────────────────────────────────┐                         │
│  │ Chimera Dev VPC (10.23.0.0/16)     │                         │
│  │                                     │                         │
│  │  ┌──────────────────────────────┐  │                         │
│  │  │ PostgreSQL RDS (CDC Source)  │  │                         │
│  │  │ shared-chimera-dev-backend   │  │                         │
│  │  └──────────────────────────────┘  │                         │
│  └────────────────────────────────────┘                         │
└─────────────────────────────────────────────────────────────────┘
                        ↓
                 Transit Gateway
                 tgw-0249a7fee2d516c33
                        ↓
┌─────────────────────────────────────────────────────────────────┐
│ Data-Sandbox Account                                              │
│                                                                   │
│  ┌────────────────────────────────────┐                         │
│  │ New Redpanda VPC (10.51.0.0/16) ⭐ │                         │
│  │                                     │                         │
│  │  ┌──────────────────────────────┐  │                         │
│  │  │ Redpanda Connect Pipeline    │  │                         │
│  │  │ - Reads CDC from PostgreSQL  │  │                         │
│  │  │ - Transforms with Bloblang   │  │                         │
│  │  │ - Writes to S3               │  │                         │
│  │  └──────────────────────────────┘  │                         │
│  │             ↓                       │                         │
│  │  ┌──────────────────────────────┐  │                         │
│  │  │ Redpanda Cluster             │  │                         │
│  │  │ (tier-2-aws-v3-arm)          │  │                         │
│  │  └──────────────────────────────┘  │                         │
│  └────────────────────────────────────┘                         │
│                     ↓                                             │
│           S3 Gateway Endpoint                                     │
│                     ↓                                             │
│  ┌────────────────────────────────────┐                         │
│  │ S3 Bucket: redpanda-ingest-raw     │                         │
│  │ Path: new-vpc-cdc/                 │                         │
│  └────────────────────────────────────┘                         │
└─────────────────────────────────────────────────────────────────┘
```

---

## PostgreSQL Configuration

### CDC Source Details
- **Endpoint:** shared-chimera-dev-backend.cluster-cbysgk6e0u2x.us-east-1.rds.amazonaws.com
- **Database:** chimera_backend
- **Authentication:** IAM-based (no hardcoded passwords)
- **Tables:**
  - public.follow_up_prompts_dedryrun
  - public.follow_ups_dedryrun
  - public.follow_up_attempts_dedryrun

### Replication Configuration
```
Slot Name: redpanda_new_vpc_slot
Publication Name: redpanda_new_vpc_pub
Snapshot Mode: initial (captures existing data + new changes)
```

**Note:** These are NEW replication slots to avoid conflicts with existing CDC pipelines.

---

## S3 Destination Configuration

### S3 Output
- **Bucket:** redpanda-ingest-raw
- **Path Prefix:** `new-vpc-cdc/`
- **Authentication:** IAM role (no access keys)

### Batching Configuration
```
Batch Count: 10 records
Batch Period: 10 seconds
Batch Size: 10 MB
```

### File Structure
```
s3://redpanda-ingest-raw/new-vpc-cdc/
├── follow_up_prompts_dedryrun/
│   └── YYYY/MM/DD/HH/
│       └── batch-<timestamp>-<uuid>.json
├── follow_ups_dedryrun/
│   └── YYYY/MM/DD/HH/
│       └── batch-<timestamp>-<uuid>.json
└── follow_up_attempts_dedryrun/
    └── YYYY/MM/DD/HH/
        └── batch-<timestamp>-<uuid>.json
```

---

## Deployment Steps

### Prerequisites
1. AWS SSO authentication configured
2. Redpanda Cloud API credentials in AWS Secrets Manager
3. Chimera cross-account role trust relationship established

### Terraform Commands

```bash
# Navigate to data-sandbox directory
cd /Users/mchen/hermes/terraform/accounts/data-sandbox

# Initialize Terraform (if not already done)
terraform init

# Plan the deployment (review changes)
terraform plan

# Apply the configuration (create all resources)
terraform apply

# Expected creation time: 10-15 minutes
```

### What Terraform Will Create

**Phase 1: VPC Infrastructure (~5 minutes)**
- VPC with DNS enabled
- Internet Gateway
- 6 subnets (3 public + 3 private)
- 3 NAT Gateways with Elastic IPs
- Route tables and associations
- Security groups

**Phase 2: Transit Gateway (~3 minutes)**
- Transit Gateway VPC attachment
- Route propagation to Chimera VPC

**Phase 3: Redpanda Resources (~5 minutes)**
- Redpanda Resource Group
- Redpanda Network
- Redpanda Cluster
- Redpanda Connect Pipeline (in stopped state)

---

## Post-Deployment Validation

### 1. Verify VPC Creation
```bash
AWS_PROFILE=data-sandbox-sso-developer \
aws ec2 describe-vpcs \
  --filters "Name=cidr,Values=10.51.0.0/16" \
  --query 'Vpcs[0].[VpcId,CidrBlock,Tags[?Key==`Name`].Value|[0]]' \
  --output table
```

### 2. Verify Transit Gateway Attachment
```bash
AWS_PROFILE=data-sandbox-sso-developer \
aws ec2 describe-transit-gateway-attachments \
  --filters "Name=transit-gateway-id,Values=tgw-0249a7fee2d516c33" \
  --query 'TransitGatewayAttachments[?State==`available`].[TransitGatewayAttachmentId,ResourceId,State]' \
  --output table
```

### 3. Test Connectivity to Chimera
```bash
# From an EC2 instance in the new VPC, test PostgreSQL connectivity
telnet shared-chimera-dev-backend.cluster-cbysgk6e0u2x.us-east-1.rds.amazonaws.com 5432
```

### 4. Verify Redpanda Resources
```bash
# List Redpanda resource groups
rpk cloud resourcegroup list

# Get cluster details
rpk cloud cluster describe chimera-cdc-new-vpc-cluster

# Check pipeline status
rpk cloud pipeline describe chimera-cdc-new-vpc-pipeline
```

### 5. Start the Pipeline (Manual Step)
```bash
# After validation, start the pipeline
terraform apply -var="redpanda_pipeline_state=running"

# Or update terraform.tfvars and reapply
```

---

## Resource Naming Convention

All resources follow this naming pattern:

| Resource Type | Naming Pattern | Example |
|--------------|----------------|---------|
| Resource Group | `chimera-cdc-new-vpc-rg` | chimera-cdc-new-vpc-rg |
| Network | `chimera-cdc-new-vpc-network` | chimera-cdc-new-vpc-network |
| Cluster | `chimera-cdc-new-vpc-cluster` | chimera-cdc-new-vpc-cluster |
| Pipeline | `chimera-cdc-new-vpc-pipeline` | chimera-cdc-new-vpc-pipeline |
| VPC | `redpanda-new-vpc-{env}` | redpanda-new-vpc-data-sandbox |
| Subnets | `redpanda-{public/private}-{az}` | redpanda-private-us-east-1a |

---

## Cost Estimation

### AWS Costs (Monthly, Estimated)

| Resource | Quantity | Unit Cost | Monthly Cost |
|----------|----------|-----------|--------------|
| NAT Gateways | 3 | ~$32/month | ~$96 |
| NAT Gateway Data Transfer | ~100GB | $0.045/GB | ~$4.50 |
| Transit Gateway Attachments | 1 | $36.50/month | ~$36.50 |
| Transit Gateway Data | ~100GB | $0.02/GB | ~$2 |
| **Total AWS** | | | **~$139/month** |

### Redpanda Cloud Costs
- Refer to Redpanda Cloud billing dashboard
- Tier-2-aws-v3-arm pricing applies
- Pipeline execution costs based on throughput

---

## Troubleshooting

### Issue: Pipeline Cannot Connect to PostgreSQL
**Solution:**
1. Verify Transit Gateway attachment is active
2. Check route tables have route to 10.23.0.0/16
3. Verify IAM role has permissions to assume cross-account role
4. Check PostgreSQL security group allows traffic from 10.51.0.0/16

### Issue: Pipeline Cannot Write to S3
**Solution:**
1. Verify S3 Gateway Endpoint exists in VPC
2. Check IAM role has s3:PutObject permissions
3. Verify bucket policy allows access from pipeline role

### Issue: VPC Creation Fails
**Solution:**
1. Check for CIDR conflicts with other VPCs
2. Verify account limits for VPCs, NAT Gateways, EIPs
3. Review Terraform error messages for specific resource failures

---

## Cleanup Instructions

To destroy all created resources:

```bash
# Stop the pipeline first (if running)
terraform apply -var="redpanda_pipeline_state=stopped"

# Wait 2 minutes for pipeline to stop

# Destroy all resources
terraform destroy

# Confirm destruction by reviewing the plan
```

**Warning:** This will delete:
- All Redpanda resources (cluster, pipeline, network, resource group)
- The entire VPC and all networking resources
- Transit Gateway attachment
- **Data in S3 will NOT be deleted** (S3 bucket managed separately)

---

## Comparison: New VPC vs Existing VPC

| Aspect | Existing VPC (Old) | New VPC (Current) |
|--------|-------------------|-------------------|
| VPC CIDR | 10.50.0.0/16 | 10.51.0.0/16 |
| Management | Manually created | Terraform-managed |
| Resource Names | Includes `-terraform` suffix | `new-vpc` designation |
| Replication Slot | iam_test_slot-terraform | redpanda_new_vpc_slot |
| S3 Path | dedryrun-tests/ | new-vpc-cdc/ |
| Isolation | Shared with other resources | Dedicated to CDC pipeline |

---

## Next Steps

1. **Deploy Infrastructure:** Run `terraform apply`
2. **Validate Connectivity:** Test PostgreSQL and S3 access
3. **Start Pipeline:** Change state to "running" and redeploy
4. **Monitor:** Check CloudWatch, Redpanda metrics, S3 output
5. **Scale:** Adjust throughput tier if needed based on actual load

---

## Related Documentation

- [REDPANDA_SUMMARY.md](./REDPANDA_SUMMARY.md) - Comprehensive deployment guide
- [templates/postgres_cdc_to_s3.yaml](./templates/postgres_cdc_to_s3.yaml) - Pipeline configuration
- [redpanda_vpc_config.tf](./redpanda_vpc_config.tf) - VPC configuration logic
- [redpanda_cdc_tgw.tf](./redpanda_cdc_tgw.tf) - Transit Gateway setup

---

## Contact

For questions or issues:
- **Team:** Data Engineering
- **Slack Channel:** #data-platform
- **On-Call:** Check PagerDuty schedule

---

**Document Version:** 1.0  
**Last Updated:** February 7, 2026
