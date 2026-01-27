# Branch: DATA-1667/Terraforming-redpanda

## Branch Overview

This branch implements Redpanda Cloud BYOC (Bring Your Own Cloud) infrastructure for streaming CDC (Change Data Capture) data from Chimera PostgreSQL to S3.

**Primary Goals:**
- Build Redpanda Cloud infrastructure (BYOC mode)
- Implement PostgreSQL CDC → S3 data pipeline
- Support cross-account IAM authentication (Data-Sandbox ↔ Chimera)
- Support multi-environment deployment (Dev reuses existing VPC, Stage/Prod creates new VPC)

---

## Architecture Overview

### Data Flow

```
┌─────────────────────────────────────────────────────────────┐
│ Chimera Account (533267194638)                              │
│                                                              │
│  ┌────────────────────────────────────────────────┐        │
│  │ Aurora PostgreSQL (chimera-dev)                │        │
│  │ - Logical Replication Enabled                  │        │
│  │ - IAM Authentication                            │        │
│  │ - Publication: redpanda_chimera_pub            │        │
│  │ - Replication Slot: redpanda_chimera_cdc_slot │        │
│  └────────────────────────────────────────────────┘        │
│                          │                                   │
└──────────────────────────┼───────────────────────────────────┘
                           │ PostgreSQL CDC via Transit Gateway
                           ↓
┌─────────────────────────────────────────────────────────────┐
│ Data-Sandbox Account (851725615284)                         │
│                                                              │
│  ┌────────────────────────────────────────────────┐        │
│  │ Redpanda BYOC Cluster                          │        │
│  │ - Type: tier-2-aws-v3-arm                      │        │
│  │ - Zones: 3 (High Availability)                 │        │
│  │ - Connection: Private                          │        │
│  │                                                │        │
│  │  ┌──────────────────────────────────────┐    │        │
│  │  │ Redpanda Connect Pipeline            │    │        │
│  │  │ - Input: PostgreSQL CDC              │    │        │
│  │  │ - Processing: Bloblang Transform     │    │        │
│  │  │ - Output: S3 Batched                 │    │        │
│  │  └──────────────────────────────────────┘    │        │
│  └────────────────────────────────────────────────┘        │
│                          │                                   │
│                          ↓ Batched JSON                     │
│  ┌────────────────────────────────────────────────┐        │
│  │ S3 Bucket                                      │        │
│  │ - Path: chimera-cdc/YYYY/MM/DD/                │        │
│  │ - Format: JSON (batched)                       │        │
│  └────────────────────────────────────────────────┘        │
└─────────────────────────────────────────────────────────────┘
```

### Network Architecture

```
Data-Sandbox VPC (10.50.0.0/16 - Dev)
     │
     ├─ Redpanda Brokers (EC2)
     ├─ Redpanda Connect Pipeline
     │
     └─ Transit Gateway (tgw-0249a7fee2d516c33)
             │
             └──> Chimera VPC (10.23.0.0/16)
                       │
                       └─ Aurora PostgreSQL
```

### Cross-Account IAM Authentication

```
Redpanda Broker (EC2)
  ↓ Instance Profile
Data-Sandbox IAM Role (redpanda-broker-role)
  ↓ AssumeRole with External ID
Chimera IAM Role (hermes-sandbox-access-role)
  ↓ RDS IAM Auth Permission
Aurora PostgreSQL (IAM Token)
```

---

## File Changes

### New Files

#### 1. **redpanda_vpc_config.tf** ⭐ Core VPC Configuration
- **Purpose:** Support conditional VPC management (existing vs new)
- **Features:**
  - Data Source to auto-query existing VPC resources
  - VPC Module to create new VPC
  - Unified Locals interface
- **Impact:** Removes hardcoded VPC ID, Subnet IDs, Route Table IDs
- **Status:** ✅ No errors

#### 2. **redpanda.tf** ⭐ Main Redpanda Configuration
- **Purpose:** Define complete Redpanda infrastructure
- **Components:**
  1. Resource Group
  2. Network (BYOVPC mode)
  3. Cluster (tier-2-aws-v3-arm)
  4. Pipeline (PostgreSQL CDC → S3)
  5. IAM Role (S3 access, optional)
  6. Secrets Manager (credential storage, optional)
- **Status:** ✅ No errors, uses template file for pipeline config

#### 3. **redpanda_variables.tf** ⭐ Variable Definitions
- **Purpose:** All Redpanda-related configuration variables (English descriptions)
- **Categories:**
  - Redpanda Provider credentials
  - Resource Group / Network / Cluster config
  - PostgreSQL Source config
  - S3 Destination config
  - Pipeline config
  - Secrets Management
- **Changes:** Removed old BYOVPC variables (moved to redpanda_vpc_config.tf)
- **Status:** ✅ No errors

#### 4. **redpanda_outputs.tf** ⭐ Output Definitions
- **Purpose:** Output Redpanda resource information (English descriptions)
- **Content:**
  - Resource Group ID/Name
  - Network ID/Name
  - Cluster ID/Name/API URL
  - Pipeline ID/Name/State
  - IAM Role ARN
  - Secrets ARN
  - VPC configuration info
- **Status:** ✅ No errors

#### 5. **redpanda_cdc_tgw.tf** ⭐ Transit Gateway Configuration
- **Purpose:** Connect Redpanda VPC to Transit Gateway
- **Features:**
  - VPC Attachment to TGW
  - Routes to Chimera VPC (10.23.0.0/16)
- **Changes:** Removed hardcoded locals, uses unified interface from redpanda_vpc_config.tf
- **Status:** ✅ No errors

#### 6. **redpanda_secrets.tf** 🔐 Secrets Manager Integration
- **Purpose:** Read Redpanda Cloud API credentials from AWS Secrets Manager (English comments)
- **Features:**
  - Auto-loads client_id and client_secret
  - No hardcoded credentials in Terraform
- **Status:** ✅ No errors

#### 7. **redpanda_iam_aurora.tf** 🔐 Aurora IAM Auth Configuration
- **Purpose:** Cross-account IAM role for Aurora PostgreSQL access
- **Features:**
  - IAM role in Data-Sandbox account
  - AssumeRole policy for Redpanda service
  - RDS IAM auth permissions
- **Status:** ✅ No errors

#### 8. **templates/postgres_cdc_to_s3.yaml** 📄 Pipeline Config Template
- **Purpose:** Redpanda Connect Pipeline YAML configuration
- **Features:**
  - PostgreSQL CDC Input (supports IAM auth)
  - Bloblang Processing (data transformation)
  - S3 Batched Output (batch writes)
- **Status:** ✅ Template file (errors expected, resolved by Terraform)

#### 9. **terraform.tfvars.example** 📄 Configuration Example (UPDATED)
- **Purpose:** Comprehensive example with all required/optional variables
- **Features:**
  - Clear REQUIRED vs OPTIONAL markers
  - Placeholder values (YOUR_*, PLACEHOLDER)
  - Prerequisites checklist
  - Deployment checklist
  - English comments explaining each section
- **Changes:** 
  - ✅ Added detailed comments for DynamoDB/S3 ARNs (optional, rarely needed)
  - ✅ All comments converted to English
  - ✅ Clear guidance on when to provide optional values
- **Status:** ✅ No errors

---

## Key Technical Decisions

### 1. **Simplified Architecture: Direct PostgreSQL → S3**
- **Decision:** Remove Kafka Topic, User, ACL components
- **Reason:** Output target is S3, no Kafka consumers needed
- **Advantages:** Simplified configuration, lower maintenance cost

### 2. **Conditional VPC Management**
- **Decision:** Support existing VPC (Dev) and new VPC (Stage/Prod)
- **Implementation:** Data Source + VPC Module + Unified Locals
- **Advantages:**
  - Dev environment reuses existing resources (cost savings)
  - Stage/Prod environments fully isolated (security)
  - Automated resource discovery (reduce human error)

### 3. **Cross-Account IAM Authentication**
- **Decision:** Use IAM Role Assumption + External ID
- **Flow:** Data-Sandbox Role → AssumeRole → Chimera Role → RDS IAM Token
- **Advantages:**
  - No hardcoded passwords
  - Temporary credentials (15-minute validity)
  - External ID prevents Confused Deputy attacks

### 4. **BYOVPC Mode**
- **Decision:** Use Redpanda BYOC (Bring Your Own Cloud)
- **Reason:** Full control of network environment, supports Transit Gateway
- **Configuration:** Provide VPC ARN, Subnet ARNs
- **Note:** DynamoDB ARN and Management Bucket ARN are **optional** and rarely needed

---

## Key Configuration Variables

### Required Variables

| Variable | Description | Example |
|----------|-------------|---------|
| `redpanda_use_existing_vpc` | Use existing VPC (true) or create new (false) | `true` (Dev), `false` (Stage/Prod) |
| `redpanda_existing_vpc_id` | Existing VPC ID (if using existing) | `vpc-0e8a897eeb7fd0142` |
| `redpanda_new_vpc_cidr` | New VPC CIDR (if creating new) | `10.60.0.0/16` |
| `postgres_dsn` | PostgreSQL connection string | `postgres://user@host:5432/db` |
| `postgres_tables` | Tables to monitor for CDC | `["public.messages"]` |
| `redpanda_s3_bucket` | S3 destination bucket | `your-bucket-name` |

### Optional Variables (Rarely Needed)

| Variable | Default | When to Provide |
|----------|---------|-----------------|
| `redpanda_dynamodb_table_arn` | `null` | ⚠️ Only if Redpanda support requests it |
| `redpanda_management_bucket_arn` | `null` | ⚠️ Only if Redpanda support requests it |
| `store_redpanda_secrets` | `true` | Set to `false` if you don't want Secrets Manager storage |

**Important:** DynamoDB and Management Bucket ARNs are **managed internally by Redpanda**. Only provide these if explicitly instructed by Redpanda support for advanced scenarios.

---

## Deployment Steps

### Prerequisites

1. ✅ Create Redpanda Cloud API credentials in AWS Secrets Manager
2. ⏳ Chimera team creates cross-account IAM role
3. ⏳ Set up PostgreSQL logical replication
4. ⏳ Create PostgreSQL publication and replication slot
5. ⏳ Create S3 bucket

### Deployment

```bash
# 1. Copy example file
cp terraform.tfvars.example terraform.tfvars

# 2. Fill in REQUIRED values (marked in the file)
# Edit terraform.tfvars and replace all placeholders:
# - VPC_ID, S3_BUCKET_NAME, PostgreSQL DSN, etc.

# 3. Initialize Terraform
terraform init

# 4. Review plan
terraform plan

# 5. Deploy (all resources at once)
terraform apply

# Optional: Step-by-step deployment for safety
# terraform apply -target=module.redpanda_network
# terraform apply -target=module.redpanda_cluster
# terraform apply -target=module.redpanda_postgres_to_s3_pipeline
```

---

## Troubleshooting

### Transit Gateway Manual Configuration

**Issue:** TGW Route Table ID cannot be auto-discovered (owned by shared-infra account)

**Solution:** See [TGW_ROUTE_TABLE_SETUP.md](./TGW_ROUTE_TABLE_SETUP.md) for:
- How to get the route table ID
- Where to configure it
- What happens without it

### DynamoDB/S3 ARN Questions

**Question:** Do I need to provide `redpanda_dynamodb_table_arn`?

**Answer:** ❌ NO - Leave it as `null` (commented out). Redpanda manages this internally. Only provide if Redpanda support explicitly asks for it.

---

## Documentation

- **[QUICK_REFERENCE.md](./QUICK_REFERENCE.md)** - Quick reference guide
- **[TGW_ROUTE_TABLE_SETUP.md](./TGW_ROUTE_TABLE_SETUP.md)** - Transit Gateway manual setup
- **[terraform.tfvars.example](./terraform.tfvars.example)** - Configuration template with all options

---

**Last Updated:** 2026-01-27  
**Status:** ✅ All files error-free, English documentation complete
