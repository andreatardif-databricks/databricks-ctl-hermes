# CTL-Stage Databricks Workspace Setup Plan

## Overview

This document outlines the implementation plan for creating a new Databricks workspace called **ctl-stage** with a **true cross-account architecture**. Unlike existing workspaces where all resources reside in the `ctl-databricks` AWS account, this workspace will have its AWS infrastructure (VPC, S3, IAM) deployed to the **us-staging** AWS account while maintaining Databricks control plane management through the existing Databricks account.

### Why This Architecture?

| Requirement | Solution |
|-------------|----------|
| Data isolation for staging environment | AWS resources in dedicated us-staging account |
| Consistent Databricks management | Same Databricks account as other workspaces |
| Cost allocation | Clear AWS billing separation |
| Security boundaries | Separate IAM, VPC, and data storage |

---

## Unity Catalog Strategy: Shared vs. Separate Metastore

A key architectural decision is whether to use the existing Unity Catalog metastore in ctl-databricks or create a new one in us-staging. This section compares both approaches to help inform the decision.

### Option A: Shared Metastore (Recommended)

Use the existing us-east-1 metastore in ctl-databricks, with storage credentials and external locations pointing to S3 buckets in us-staging.

```
┌─────────────────────────────────────────────────────────────────┐
│                    ctl-databricks (135624721198)                │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │              Unity Catalog Metastore (us-east-1)        │    │
│  │  ┌─────────────┐ ┌─────────────┐ ┌─────────────────┐    │    │
│  │  │ctl_dev_*    │ │ctl_prod_*   │ │ctl_stage_*      │    │    │
│  │  │(OPEN)       │ │(ISOLATED)   │ │(ISOLATED)       │    │    │
│  │  └─────────────┘ └─────────────┘ └─────────────────┘    │    │
│  └─────────────────────────────────────────────────────────┘    │
│                              │                                   │
│                    Storage Credentials                           │
│                              │                                   │
└──────────────────────────────┼───────────────────────────────────┘
                               │
        ┌──────────────────────┼──────────────────────┐
        ▼                      ▼                      ▼
┌──────────────┐      ┌──────────────┐      ┌──────────────┐
│ctl-databricks│      │ctl-databricks│      │  us-staging  │
│   S3 (dev)   │      │  S3 (prod)   │      │ S3 (stage)   │
└──────────────┘      └──────────────┘      └──────────────┘
```

#### Pros

| Benefit | Description |
|---------|-------------|
| **Centralized Governance** | Single place to manage all access policies, audit logs, and permissions |
| **Cross-workspace Data Sharing** | Easy to share tables between ctl-dev, ctl-prod, and ctl-stage using `GRANT` statements |
| **Unified Lineage** | Data lineage tracked across all workspaces in one place |
| **Simpler Administration** | One metastore to manage, backup, and monitor |
| **Delta Sharing** | Share data externally from a single point |
| **Consistent Naming** | All catalogs follow same conventions visible in one catalog explorer |
| **Cost Efficiency** | No additional metastore infrastructure to maintain |

#### Cons

| Drawback | Description |
|----------|-------------|
| **Blast Radius** | Metastore misconfiguration affects ALL workspaces |
| **Cross-account Complexity** | Need IAM roles and storage credentials for each account |
| **Permission Leakage Risk** | Accidental grants could expose staging data to prod users (mitigated by ISOLATED mode) |
| **Noisy Neighbor** | Heavy queries in one workspace could impact metastore performance for others |
| **Compliance Concerns** | Auditors may question why staging/prod share governance infrastructure |
| **Deployment Dependencies** | Changes to metastore require coordination across teams |

---

### Option B: Separate Metastore

Create a new metastore in us-staging with complete isolation from ctl-databricks.

```
┌─────────────────────────────────────┐    ┌─────────────────────────────────────┐
│     ctl-databricks (135624721198)   │    │       us-staging (092841053073)     │
│  ┌─────────────────────────────┐    │    │  ┌─────────────────────────────┐    │
│  │  Metastore (us-east-1)      │    │    │  │  Metastore (us-east-1)      │    │
│  │  ┌───────────┐ ┌──────────┐ │    │    │  │  ┌─────────────────┐        │    │
│  │  │ctl_dev_*  │ │ctl_prod_*│ │    │    │  │  │ctl_stage_*      │        │    │
│  │  └───────────┘ └──────────┘ │    │    │  │  └─────────────────┘        │    │
│  └─────────────────────────────┘    │    │  └─────────────────────────────┘    │
│               │                      │    │               │                     │
│               ▼                      │    │               ▼                     │
│  ┌─────────────────────────────┐    │    │  ┌─────────────────────────────┐    │
│  │   S3 (dev + prod data)      │    │    │  │   S3 (stage data)           │    │
│  └─────────────────────────────┘    │    │  └─────────────────────────────┘    │
└─────────────────────────────────────┘    └─────────────────────────────────────┘
              (No connection between metastores)
```

#### Pros

| Benefit | Description |
|---------|-------------|
| **Complete Isolation** | Staging environment fully separated - no risk of cross-environment access |
| **Independent Lifecycle** | Can upgrade, test, or break staging metastore without affecting prod |
| **Cleaner Compliance Story** | Clear boundary for auditors - "staging data never touches prod infrastructure" |
| **Simpler IAM** | No cross-account storage credentials needed |
| **Performance Isolation** | Staging workloads cannot impact prod metastore performance |
| **Disaster Recovery** | Can restore staging independently |
| **Experimentation Freedom** | Test new Unity Catalog features in staging without risk |

#### Cons

| Drawback | Description |
|----------|-------------|
| **No Data Sharing** | Cannot easily share/reference tables between staging and prod |
| **Duplicate Administration** | Two metastores to manage, monitor, backup |
| **Inconsistent Governance** | Policies must be manually replicated across metastores |
| **No Cross-environment Lineage** | Cannot track data flow from staging to prod in one view |
| **Delta Sharing Complexity** | Need separate sharing configurations per metastore |
| **Higher Cost** | Additional metastore bucket, IAM roles, potential Databricks costs |
| **Catalog Name Collisions** | Could have `raw` catalog in both - confusing for users |

---

### Decision Matrix

| Factor | Shared (A) | Separate (B) | Notes |
|--------|------------|--------------|-------|
| **Data sharing needed?** | Easy | Hard | Promoting data stage -> prod favors A |
| **Strict compliance requirements?** | Harder to prove | Easier to prove | ISOLATED mode mitigates A concerns |
| **Team size** | Better for small teams | Better for large orgs | Small team = less overhead with A |
| **Risk tolerance** | Higher blast radius | Lower blast radius | Staging is lower risk environment |
| **Operational overhead** | Lower | Higher | One metastore vs two |
| **Cross-env testing** | Easy (same catalogs) | Hard (separate catalogs) | Testing workflows favor A |

---

### Recommended Approach: Shared Metastore with ISOLATED Catalogs

For ctl-stage, we recommend **Option A (Shared Metastore)** with the following safeguards:

1. **ISOLATED Catalog Mode**: All ctl_stage_* catalogs use `isolation_mode = "ISOLATED"` to restrict visibility

2. **Workspace Bindings**: Explicitly bind catalogs to specific workspaces

```hcl
# Bind ctl_stage_raw to only ctl-stage workspace
resource "databricks_catalog_workspace_binding" "ctl_stage_raw" {
  securable_name = "ctl_stage_raw"
  workspace_id   = databricks_mws_workspaces.ctl_stage.workspace_id
  binding_type   = "BINDING_TYPE_READ_WRITE"
}
```

3. **Centralized Permission Management**: All grants managed from ctl-databricks terraform

4. **Audit Logging**: Single audit log stream for compliance review

#### Why This Works for Our Use Case

- **Small team**: Less operational overhead with single metastore
- **Data promotion workflows**: Easy to share reference data or promote tables from staging
- **Compliance via isolation**: ISOLATED mode + workspace bindings provide security boundary
- **Central governance**: Finer control from ctl-databricks as requested

---

## Architecture Diagrams

### High-Level Architecture

```mermaid
graph TB
    subgraph "Databricks Control Plane"
        DCP[Databricks Account<br/>accounts.cloud.databricks.com]
    end

    subgraph "us-staging AWS Account (092841053073)"
        subgraph "us-east-1"
            VPC[VPC<br/>10.180.0.0/16]
            S3_ROOT[S3: Workspace Root Storage]
            S3_DATA[S3: ctl-stage Data Buckets]
            IAM_CROSS[IAM: Cross-Account Role<br/>for Databricks]
            IAM_STORAGE[IAM: Storage Credential Role<br/>for Unity Catalog]

            subgraph "Private Subnets"
                CLUSTER[Databricks Clusters]
            end
        end
    end

    subgraph "ctl-databricks AWS Account (135624721198)"
        SECRETS[AWS Secrets Manager<br/>Databricks Credentials]
        STATE[S3: Terraform State]
        METASTORE[Unity Catalog Metastore<br/>us-east-1]
        S3_META[S3: Metastore Bucket<br/>ctl-databricks-metastore-us-east-1]
    end

    subgraph "Spacelift"
        STACK[Spacelift Stack<br/>hermes-us-staging-ctl-stage]
    end

    DCP -->|Manages Workspace| VPC
    DCP -->|Manages| METASTORE
    METASTORE -->|Storage Credential| IAM_STORAGE
    IAM_STORAGE -->|Cross-Account Access| S3_DATA
    IAM_CROSS -->|Trust| DCP
    STACK -->|Deploys to| VPC
    STACK -->|Reads secrets| SECRETS
    CLUSTER -->|Stores data| S3_DATA
```

### Unity Catalog Cross-Account Architecture

```mermaid
graph LR
    subgraph "ctl-databricks (135624721198)"
        META[Metastore: us-east-1]
        META_BUCKET[S3: Metastore Root]
        STORAGE_CRED[Storage Credential:<br/>ctl-stage-data-access]
    end

    subgraph "us-staging (092841053073)"
        IAM_ROLE[IAM Role:<br/>ctl-stage-unity-catalog-access]
        S3_RAW[S3: ctl-stage-raw]
        S3_BRONZE[S3: ctl-stage-bronze]
        S3_SILVER[S3: ctl-stage-silver]

        EXT_RAW[External Location:<br/>ctl-stage-raw]
        EXT_BRONZE[External Location:<br/>ctl-stage-bronze]
        EXT_SILVER[External Location:<br/>ctl-stage-silver]
    end

    META --> STORAGE_CRED
    STORAGE_CRED -->|Assumes| IAM_ROLE
    IAM_ROLE -->|Read/Write| S3_RAW
    IAM_ROLE -->|Read/Write| S3_BRONZE
    IAM_ROLE -->|Read/Write| S3_SILVER

    EXT_RAW --> S3_RAW
    EXT_BRONZE --> S3_BRONZE
    EXT_SILVER --> S3_SILVER
```

### Cross-Account Trust Relationship

```mermaid
sequenceDiagram
    participant SL as Spacelift
    participant CTL as ctl-databricks Account
    participant US as us-staging Account
    participant DB as Databricks Control Plane

    Note over SL,DB: Infrastructure Deployment Flow
    SL->>CTL: 1. Read Databricks credentials from Secrets Manager
    SL->>US: 2. Assume IAM role in us-staging
    SL->>US: 3. Create VPC, S3, IAM resources
    SL->>DB: 4. Register workspace with Databricks MWS API
    DB->>US: 5. Validate cross-account role
    DB->>US: 6. Deploy Databricks runtime to VPC

    Note over SL,DB: Runtime Operation Flow
    DB->>US: Launches clusters in VPC
    US->>US: Clusters read/write to S3
    DB->>US: Unity Catalog accesses metastore bucket
```

### Network Architecture

```mermaid
graph TB
    subgraph "us-staging Account - VPC (10.180.0.0/16)"
        subgraph "Availability Zone A"
            PRIV_A[Private Subnet A<br/>10.180.0.0/19]
        end
        subgraph "Availability Zone B"
            PRIV_B[Private Subnet B<br/>10.180.32.0/19]
        end
        subgraph "Availability Zone C"
            PRIV_C[Private Subnet C<br/>10.180.64.0/19]
        end
        subgraph "NAT Subnet"
            NAT[NAT Gateway]
            IGW[Internet Gateway]
        end

        subgraph "VPC Endpoints"
            S3_EP[S3 Gateway Endpoint]
            STS_EP[STS Interface Endpoint]
            SM_EP[Secrets Manager Endpoint]
        end
    end

    subgraph "Databricks Control Plane"
        CTRL[Control Plane<br/>44.234.x.x/28]
        RELAY[Secure Cluster Connectivity Relay]
    end

    PRIV_A --> NAT
    PRIV_B --> NAT
    PRIV_C --> NAT
    NAT --> IGW
    IGW --> CTRL
    PRIV_A --> S3_EP
    PRIV_B --> S3_EP
    PRIV_C --> S3_EP
    CTRL --> RELAY
    RELAY --> PRIV_A
```

---

## Account Information

| Account | Account ID | Purpose | Region |
|---------|------------|---------|--------|
| **us-staging** | 092841053073 | Workspace infrastructure + data storage | us-east-1 |
| **ctl-databricks** | 135624721198 | Terraform state + Databricks credentials | us-east-1 |
| **Databricks Account** | 2d75495c-f726-4a26-92a0-4d969b1874be | Control plane management | N/A |

---

## Implementation Phases

### Phase 1: Bootstrap us-staging Account

**Estimated Effort: 1-2 days**

The bootstrap phase creates foundational resources that must exist before Spacelift can manage the account.

#### Resources Created

```mermaid
graph LR
    subgraph "Bootstrap Resources"
        S3[S3 Bucket<br/>hermes-us-staging-terraform-state]
        KMS[KMS Key<br/>Terraform state encryption]
        IAM[IAM Role<br/>hermes-us-staging-spacelift-deploy]
        DDB[DynamoDB Table<br/>terraform-lock-table]
    end

    S3 --> KMS
    IAM -->|Full access| S3
```

#### Directory Structure

```
terraform/bootstrap/us-staging/
├── providers.tf          # AWS provider configuration
├── s3.tf                 # Terraform state bucket
├── kms.tf                # Encryption key for state
├── dynamodb.tf           # State locking table
├── spacelift.tf          # Spacelift deployment IAM role
├── variables.tf          # Input variables
├── outputs.tf            # Output values
└── terraform.tfvars      # Variable values
```

#### Key Terraform Resources

**S3 State Bucket** (`s3.tf`):
```hcl
resource "aws_s3_bucket" "terraform_state" {
  bucket = "hermes-us-staging-terraform-state"

  tags = {
    Name        = "hermes-us-staging-terraform-state"
    Environment = "staging"
    ManagedBy   = "terraform-bootstrap"
  }
}

resource "aws_s3_bucket_versioning" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "terraform_state" {
  bucket = aws_s3_bucket.terraform_state.id

  rule {
    id     = "expire-old-versions"
    status = "Enabled"

    noncurrent_version_expiration {
      noncurrent_days = 90
    }
  }
}
```

**Spacelift IAM Role** (`spacelift.tf`):
```hcl
resource "aws_iam_role" "spacelift_deploy" {
  name = "hermes-us-staging-spacelift-deploy"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::324880187172:root"  # Spacelift AWS account
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.spacelift_external_id
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "spacelift_admin" {
  role       = aws_iam_role.spacelift_deploy.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}
```

#### Deployment Steps

```bash
# 1. Navigate to bootstrap directory
cd terraform/bootstrap/us-staging

# 2. Initialize with local backend (bootstrap chicken-egg)
tofu init

# 3. Plan and review
tofu plan -out=bootstrap.tfplan

# 4. Apply bootstrap resources
tofu apply bootstrap.tfplan

# 5. Migrate state to S3 (after bucket created)
# Update providers.tf to use S3 backend, then:
tofu init -migrate-state
```

---

### Phase 2: Spacelift Stack Registration

**Estimated Effort: 0.5 days**

Register the new workspace stack with Spacelift so it can manage deployments.

#### Directory Structure

```
terraform/spacelift/us-staging/ctl-stage/
├── main.tf               # Spacelift stack definition
├── providers.tf          # Spacelift provider config
├── variables.tf          # Input variables
└── terraform.tfvars      # Stack configuration
```

#### Spacelift Stack Configuration

```hcl
resource "spacelift_stack" "ctl_stage" {
  name        = "hermes-us-staging-ctl-stage"
  description = "CTL Stage Databricks workspace in us-staging account"

  repository   = "hermes"
  branch       = "main"
  project_root = "terraform/accounts/us-staging/ctl-stage"

  terraform_version     = "1.10.6"
  terraform_workflow_tool = "OPEN_TOFU"

  autodeploy = false  # Require manual approval

  labels = [
    "account:us-staging",
    "workspace:ctl-stage",
    "environment:staging",
    "team:data-engineering"
  ]
}

resource "spacelift_aws_integration_attachment" "ctl_stage" {
  integration_id = spacelift_aws_integration.us_staging.id
  stack_id       = spacelift_stack.ctl_stage.id
  read           = true
  write          = true
}

resource "spacelift_aws_integration" "us_staging" {
  name                           = "us-staging-integration"
  role_arn                       = "arn:aws:iam::092841053073:role/hermes-us-staging-spacelift-deploy"
  generate_credentials_in_worker = true

  labels = ["account:us-staging"]
}
```

#### Stack Dependency Flow

```mermaid
graph TD
    BOOTSTRAP[Bootstrap Stack<br/>Manual Apply] --> SPACELIFT_REG[Spacelift Registration<br/>Creates Stack]
    SPACELIFT_REG --> WORKSPACE[Workspace Stack<br/>Spacelift Manages]
    WORKSPACE --> UNITY[Unity Catalog<br/>Spacelift Manages]
    WORKSPACE --> USERBASE[User Base<br/>Spacelift Manages]
```

---

### Phase 3: Workspace Infrastructure

**Estimated Effort: 2-3 days**

This is the main phase where all Databricks workspace resources are created.

#### Directory Structure

```
terraform/accounts/us-staging/ctl-stage/
├── main.tf                    # Main configuration
├── providers.tf               # AWS + Databricks providers
├── versions.tf                # Provider version constraints
├── variables.tf               # Input variables
├── outputs.tf                 # Output values
├── locals.tf                  # Local values
├── vpc.tf                     # VPC and networking
├── security_groups.tf         # Security group rules
├── s3.tf                      # S3 buckets (root storage, metastore)
├── iam.tf                     # IAM roles and policies
├── databricks_workspace.tf    # MWS workspace creation
├── databricks_mws.tf          # MWS credentials, storage, network
├── unity_catalog.tf           # Unity Catalog configuration
└── terraform.tfvars           # Variable values
```

#### Provider Configuration

```hcl
# providers.tf

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    databricks = {
      source  = "databricks/databricks"
      version = "~> 1.50"
    }
  }

  backend "s3" {
    bucket         = "hermes-us-staging-terraform-state"
    key            = "ctl-stage/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "terraform-lock-table"
  }
}

# AWS provider for us-staging account
provider "aws" {
  region = "us-east-1"

  default_tags {
    tags = {
      Environment = "staging"
      Project     = "ctl-stage"
      ManagedBy   = "terraform"
      Repository  = "hermes"
    }
  }
}

# AWS provider for ctl-databricks (to read secrets)
provider "aws" {
  alias  = "ctl_databricks"
  region = "us-east-1"

  assume_role {
    role_arn = "arn:aws:iam::135624721198:role/hermes-cross-account-secrets-read"
  }
}

# Databricks provider (account-level API)
provider "databricks" {
  alias      = "mws"
  host       = "https://accounts.cloud.databricks.com"
  account_id = var.databricks_account_id

  client_id     = data.aws_secretsmanager_secret_version.databricks_credentials.client_id
  client_secret = data.aws_secretsmanager_secret_version.databricks_credentials.client_secret
}

# Databricks provider (workspace-level API) - configured after workspace creation
provider "databricks" {
  alias = "workspace"
  host  = databricks_mws_workspaces.ctl_stage.workspace_url
  token = databricks_mws_workspaces.ctl_stage.token[0].token_value
}
```

#### VPC Configuration

```hcl
# vpc.tf

locals {
  vpc_cidr = "10.180.0.0/16"
  azs      = ["us-east-1a", "us-east-1b", "us-east-1c"]

  private_subnets = [
    "10.180.0.0/19",   # AZ-A
    "10.180.32.0/19",  # AZ-B
    "10.180.64.0/19",  # AZ-C
  ]

  nat_subnet = "10.180.128.0/24"
}

resource "aws_vpc" "main" {
  cidr_block           = local.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name = "ctl-stage-vpc"
  }
}

resource "aws_subnet" "private" {
  count             = length(local.private_subnets)
  vpc_id            = aws_vpc.main.id
  cidr_block        = local.private_subnets[count.index]
  availability_zone = local.azs[count.index]

  tags = {
    Name = "ctl-stage-private-${local.azs[count.index]}"
  }
}

resource "aws_subnet" "nat" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = local.nat_subnet
  availability_zone       = local.azs[0]
  map_public_ip_on_launch = true

  tags = {
    Name = "ctl-stage-nat"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "ctl-stage-igw"
  }
}

resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.nat.id

  tags = {
    Name = "ctl-stage-nat-gw"
  }
}

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "ctl-stage-nat-eip"
  }
}

# VPC Endpoints for AWS services
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.us-east-1.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]

  tags = {
    Name = "ctl-stage-s3-endpoint"
  }
}

resource "aws_vpc_endpoint" "sts" {
  vpc_id              = aws_vpc.main.id
  service_name        = "com.amazonaws.us-east-1.sts"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = aws_subnet.private[*].id
  security_group_ids  = [aws_security_group.vpc_endpoints.id]
  private_dns_enabled = true

  tags = {
    Name = "ctl-stage-sts-endpoint"
  }
}
```

#### Cross-Account IAM Role for Databricks

```hcl
# iam.tf

# Data source for Databricks cross-account policy
data "databricks_aws_assume_role_policy" "this" {
  external_id = var.databricks_account_id
}

data "databricks_aws_crossaccount_policy" "this" {}

# Cross-account role that Databricks control plane will assume
resource "aws_iam_role" "databricks_cross_account" {
  name               = "ctl-stage-databricks-crossaccount"
  assume_role_policy = data.databricks_aws_assume_role_policy.this.json

  tags = {
    Name = "ctl-stage-databricks-crossaccount"
  }
}

resource "aws_iam_role_policy" "databricks_cross_account" {
  name   = "ctl-stage-databricks-crossaccount-policy"
  role   = aws_iam_role.databricks_cross_account.id
  policy = data.databricks_aws_crossaccount_policy.this.json
}

# Unity Catalog metastore access role
resource "aws_iam_role" "unity_catalog_metastore" {
  name = "ctl-stage-unity-catalog-metastore-access"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.databricks_account_id
          }
        }
      },
      {
        Effect = "Allow"
        Principal = {
          AWS = aws_iam_role.unity_catalog_metastore.arn
        }
        Action = "sts:AssumeRole"
      }
    ]
  })
}

resource "aws_iam_role_policy" "unity_catalog_metastore" {
  name = "ctl-stage-unity-catalog-metastore-policy"
  role = aws_iam_role.unity_catalog_metastore.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = [
          aws_s3_bucket.metastore.arn,
          "${aws_s3_bucket.metastore.arn}/*"
        ]
      }
    ]
  })
}
```

#### Databricks MWS Workspace Creation

```hcl
# databricks_mws.tf

# Register credentials with Databricks
resource "databricks_mws_credentials" "this" {
  provider         = databricks.mws
  account_id       = var.databricks_account_id
  role_arn         = aws_iam_role.databricks_cross_account.arn
  credentials_name = "ctl-stage-credentials"

  depends_on = [aws_iam_role_policy.databricks_cross_account]
}

# Register storage configuration
resource "databricks_mws_storage_configurations" "this" {
  provider                   = databricks.mws
  account_id                 = var.databricks_account_id
  bucket_name                = aws_s3_bucket.root_storage.id
  storage_configuration_name = "ctl-stage-storage"
}

# Register network configuration
resource "databricks_mws_networks" "this" {
  provider           = databricks.mws
  account_id         = var.databricks_account_id
  network_name       = "ctl-stage-network"
  vpc_id             = aws_vpc.main.id
  subnet_ids         = aws_subnet.private[*].id
  security_group_ids = [aws_security_group.databricks.id]
}

# Create the workspace
resource "databricks_mws_workspaces" "ctl_stage" {
  provider       = databricks.mws
  account_id     = var.databricks_account_id
  aws_region     = "us-east-1"
  workspace_name = "ctl-stage"

  credentials_id           = databricks_mws_credentials.this.credentials_id
  storage_configuration_id = databricks_mws_storage_configurations.this.storage_configuration_id
  network_id               = databricks_mws_networks.this.network_id

  token {
    comment          = "Terraform provisioning token"
    lifetime_seconds = 86400 * 60  # 60 days
  }
}
```

---

### Phase 4: Unity Catalog Configuration

**Estimated Effort: 0.5-1 day**

#### Decision: Shared Metastore from ctl-databricks (Recommended)

For compliance and centralized governance, we will use the **existing us-east-1 metastore** in ctl-databricks rather than creating a new one. This approach provides:

| Benefit | Description |
|---------|-------------|
| **Centralized Governance** | Single point of control for data access policies |
| **Compliance** | Consistent audit trail across all workspaces |
| **Data Sharing** | Easy to share data between ctl-stage and other workspaces |
| **Finer Control** | Manage permissions from ctl-databricks account |

#### How Cross-Account Unity Catalog Works

```mermaid
sequenceDiagram
    participant WS as ctl-stage Workspace
    participant META as Metastore (ctl-databricks)
    participant SC as Storage Credential
    participant IAM as IAM Role (us-staging)
    participant S3 as S3 Bucket (us-staging)

    Note over WS,S3: Query Execution Flow
    WS->>META: 1. Query table in ctl_stage_raw catalog
    META->>META: 2. Lookup external location for table
    META->>SC: 3. Get storage credential for location
    SC->>IAM: 4. Assume cross-account IAM role
    IAM->>S3: 5. Generate temporary S3 credentials
    S3-->>WS: 6. Return data to workspace
```

#### Step 1: Create IAM Role in us-staging for Unity Catalog

This role will be assumed by Unity Catalog to access S3 buckets in the us-staging account.

```hcl
# In terraform/accounts/us-staging/ctl-stage/iam_unity_catalog.tf

# IAM role that Unity Catalog will assume to access us-staging S3 buckets
resource "aws_iam_role" "unity_catalog_access" {
  name = "ctl-stage-unity-catalog-access"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          # Unity Catalog's AWS account for us-east-1
          AWS = "arn:aws:iam::414351767826:role/unity-catalog-prod-UCMasterRole-14S5ZJVKOTYTL"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.databricks_account_id
          }
        }
      },
      {
        # Self-assume for credential regeneration
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::092841053073:root"
        }
        Action = "sts:AssumeRole"
        Condition = {
          ArnEquals = {
            "aws:PrincipalArn" = "arn:aws:iam::092841053073:role/ctl-stage-unity-catalog-access"
          }
        }
      }
    ]
  })

  tags = {
    Name    = "ctl-stage-unity-catalog-access"
    Purpose = "Unity Catalog cross-account access from ctl-databricks"
  }
}

# Policy granting access to ctl-stage data buckets
resource "aws_iam_role_policy" "unity_catalog_s3_access" {
  name = "ctl-stage-unity-catalog-s3-access"
  role = aws_iam_role.unity_catalog_access.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
          "s3:GetBucketLocation"
        ]
        Resource = [
          aws_s3_bucket.ctl_stage_raw.arn,
          "${aws_s3_bucket.ctl_stage_raw.arn}/*",
          aws_s3_bucket.ctl_stage_bronze.arn,
          "${aws_s3_bucket.ctl_stage_bronze.arn}/*",
          aws_s3_bucket.ctl_stage_silver.arn,
          "${aws_s3_bucket.ctl_stage_silver.arn}/*"
        ]
      },
      {
        # Required for Unity Catalog credential vending
        Effect = "Allow"
        Action = [
          "sts:AssumeRole"
        ]
        Resource = [
          "arn:aws:iam::092841053073:role/ctl-stage-unity-catalog-access"
        ]
      }
    ]
  })
}
```

#### Step 2: Create S3 Buckets for Data Storage in us-staging

```hcl
# In terraform/accounts/us-staging/ctl-stage/s3_data.tf

locals {
  data_buckets = ["raw", "bronze", "silver"]
}

resource "aws_s3_bucket" "ctl_stage_raw" {
  bucket = "ctl-stage-raw-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name        = "ctl-stage-raw"
    Environment = "staging"
    Layer       = "raw"
  }
}

resource "aws_s3_bucket" "ctl_stage_bronze" {
  bucket = "ctl-stage-bronze-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name        = "ctl-stage-bronze"
    Environment = "staging"
    Layer       = "bronze"
  }
}

resource "aws_s3_bucket" "ctl_stage_silver" {
  bucket = "ctl-stage-silver-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name        = "ctl-stage-silver"
    Environment = "staging"
    Layer       = "silver"
  }
}

# Enable versioning for data protection
resource "aws_s3_bucket_versioning" "data_buckets" {
  for_each = toset(["ctl_stage_raw", "ctl_stage_bronze", "ctl_stage_silver"])

  bucket = aws_s3_bucket[each.key].id
  versioning_configuration {
    status = "Enabled"
  }
}

# Server-side encryption with KMS
resource "aws_s3_bucket_server_side_encryption_configuration" "data_buckets" {
  for_each = toset(["ctl_stage_raw", "ctl_stage_bronze", "ctl_stage_silver"])

  bucket = aws_s3_bucket[each.key].id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm     = "aws:kms"
      kms_master_key_id = aws_kms_key.data_encryption.arn
    }
  }
}
```

#### Step 3: Create Storage Credential in Unity Catalog (ctl-databricks)

This is created in the ctl-databricks account's terraform, pointing to the us-staging IAM role.

```hcl
# In terraform/accounts/ctl-databricks/shared-infrastructure/unity_catalog_ctl_stage.tf

# Storage credential for accessing us-staging S3 buckets
resource "databricks_storage_credential" "ctl_stage_access" {
  name    = "ctl-stage-data-access"
  comment = "Cross-account access to ctl-stage data buckets in us-staging"

  aws_iam_role {
    role_arn = "arn:aws:iam::092841053073:role/ctl-stage-unity-catalog-access"
  }

  owner = "data-engineering"
}

# Grant usage to the ctl-stage workspace
resource "databricks_grants" "storage_credential_ctl_stage" {
  storage_credential = databricks_storage_credential.ctl_stage_access.id

  grant {
    principal  = "data-engineering"
    privileges = ["ALL_PRIVILEGES"]
  }
}
```

#### Step 4: Create External Locations for Data Buckets

```hcl
# In terraform/accounts/ctl-databricks/shared-infrastructure/unity_catalog_ctl_stage.tf

# External location for raw data
resource "databricks_external_location" "ctl_stage_raw" {
  name            = "ctl-stage-raw"
  url             = "s3://ctl-stage-raw-092841053073/"
  credential_name = databricks_storage_credential.ctl_stage_access.name
  comment         = "Raw data layer for ctl-stage workspace"
  owner           = "data-engineering"
}

# External location for bronze data
resource "databricks_external_location" "ctl_stage_bronze" {
  name            = "ctl-stage-bronze"
  url             = "s3://ctl-stage-bronze-092841053073/"
  credential_name = databricks_storage_credential.ctl_stage_access.name
  comment         = "Bronze data layer for ctl-stage workspace"
  owner           = "data-engineering"
}

# External location for silver data
resource "databricks_external_location" "ctl_stage_silver" {
  name            = "ctl-stage-silver"
  url             = "s3://ctl-stage-silver-092841053073/"
  credential_name = databricks_storage_credential.ctl_stage_access.name
  comment         = "Silver data layer for ctl-stage workspace"
  owner           = "data-engineering"
}

# Grant permissions on external locations
resource "databricks_grants" "external_locations_ctl_stage" {
  for_each = toset(["ctl_stage_raw", "ctl_stage_bronze", "ctl_stage_silver"])

  external_location = databricks_external_location[each.key].id

  grant {
    principal  = "data-engineering"
    privileges = ["ALL_PRIVILEGES"]
  }
}
```

#### Step 5: Create Catalogs with Managed Locations

```hcl
# In terraform/accounts/ctl-databricks/shared-infrastructure/unity_catalog_ctl_stage.tf

# Assign existing metastore to ctl-stage workspace
resource "databricks_metastore_assignment" "ctl_stage" {
  workspace_id         = data.databricks_mws_workspaces.ctl_stage.workspace_id
  metastore_id         = data.databricks_metastore.us_east_1.id
  default_catalog_name = "ctl_stage_raw"
}

# Create catalogs using existing hermes module
module "catalog_ctl_stage_raw" {
  source = "../../../modules/databricks/catalog"

  catalog_name     = "ctl_stage_raw"
  comment          = "Raw data catalog for ctl-stage - data stored in us-staging account"
  owner            = "data-engineering"
  storage_root     = databricks_external_location.ctl_stage_raw.url
  isolation_mode   = "ISOLATED"

  permissions = {
    "data-engineering" = "ALL_PRIVILEGES"
    "data-science"     = "USE_CATALOG"
  }

  depends_on = [databricks_metastore_assignment.ctl_stage]
}

module "catalog_ctl_stage_bronze" {
  source = "../../../modules/databricks/catalog"

  catalog_name     = "ctl_stage_bronze"
  comment          = "Bronze data catalog for ctl-stage"
  owner            = "data-engineering"
  storage_root     = databricks_external_location.ctl_stage_bronze.url
  isolation_mode   = "ISOLATED"

  permissions = {
    "data-engineering" = "ALL_PRIVILEGES"
    "data-science"     = "USE_CATALOG"
  }

  depends_on = [databricks_metastore_assignment.ctl_stage]
}

module "catalog_ctl_stage_silver" {
  source = "../../../modules/databricks/catalog"

  catalog_name     = "ctl_stage_silver"
  comment          = "Silver data catalog for ctl-stage"
  owner            = "data-engineering"
  storage_root     = databricks_external_location.ctl_stage_silver.url
  isolation_mode   = "ISOLATED"

  permissions = {
    "data-engineering" = "ALL_PRIVILEGES"
    "data-science"     = "READ_ONLY"
  }

  depends_on = [databricks_metastore_assignment.ctl_stage]
}
```

#### Key Points About This Architecture

1. **Metastore stays in ctl-databricks**: The us-east-1 metastore remains the central governance point
2. **Data lives in us-staging**: All table data is stored in S3 buckets within the us-staging account
3. **Cross-account IAM**: Unity Catalog assumes an IAM role in us-staging to access data
4. **External Locations**: Map S3 paths in us-staging to Unity Catalog
5. **Catalog Isolation**: Each catalog uses `ISOLATED` mode for workspace-level access control

---

### Phase 5: Okta Integration

**Estimated Effort: 0.5 days**

#### Okta Application Setup

```mermaid
sequenceDiagram
    participant User
    participant Okta
    participant DB as Databricks Workspace

    User->>Okta: 1. Click "Databricks - ctl-stage" tile
    Okta->>Okta: 2. Validate user is in allowed group
    Okta->>DB: 3. SAML assertion with user identity
    DB->>DB: 4. Map Okta groups to Databricks groups
    DB->>User: 5. Redirect to workspace with session
```

#### Terraform Configuration

```hcl
# okta.tf (may be in separate repo or add Okta provider to hermes)

resource "okta_app_saml" "databricks_ctl_stage" {
  label             = "Databricks - ctl-stage"
  sso_url           = "https://ctl-stage.cloud.databricks.com/saml/consume"
  recipient         = "https://ctl-stage.cloud.databricks.com/saml/consume"
  destination       = "https://ctl-stage.cloud.databricks.com/saml/consume"
  audience          = "https://ctl-stage.cloud.databricks.com/saml/consume"
  subject_name_format = "urn:oasis:names:tc:SAML:1.1:nameid-format:emailAddress"

  attribute_statements {
    type   = "EXPRESSION"
    name   = "email"
    values = ["user.email"]
  }
}

resource "okta_group" "databricks_ctl_stage_users" {
  name        = "databricks-ctl-stage-users"
  description = "Users with access to ctl-stage Databricks workspace"
}

resource "okta_app_group_assignment" "databricks_ctl_stage" {
  app_id   = okta_app_saml.databricks_ctl_stage.id
  group_id = okta_group.databricks_ctl_stage_users.id
}
```

---

## Effort Summary

| Phase | Tasks | Effort | Dependencies |
|-------|-------|--------|--------------|
| **1. Bootstrap** | S3, KMS, IAM, DynamoDB | 1-2 days | AWS account access |
| **2. Spacelift** | Stack registration | 0.5 days | Bootstrap complete |
| **3. Workspace** | VPC, S3, IAM, MWS workspace | 2-3 days | Spacelift stack ready |
| **4. Unity Catalog** | Metastore, catalogs, permissions | 0.5-1 day | Workspace created |
| **5. Okta** | SAML app, groups | 0.5 days | Workspace URL available |
| **6. Testing** | Validation, connectivity tests | 1 day | All above complete |
| | | | |
| **Total** | | **6-8 days** | |

---

## Existing Hermes Modules to Reuse

The following modules in this repository can be directly reused:

| Module | Path | Purpose |
|--------|------|---------|
| Catalog | `terraform/modules/databricks/catalog/` | Create Unity Catalog catalogs |
| Schema | `terraform/modules/databricks/schema/` | Create schemas within catalogs |
| Storage Credential | `terraform/modules/databricks/storage-credential/` | Configure S3 access |
| External Location | `terraform/modules/databricks/external-location/` | Register external S3 paths |
| Service Principal | `terraform/modules/databricks/service-principal/` | Create automation identities |
| Connection | `terraform/modules/databricks/connection/` | Lakeflow Connect sources |

---

## New Code Required

| Component | Description | Effort |
|-----------|-------------|--------|
| Bootstrap module | Reusable bootstrap for any new account | 0.5 days |
| MWS workspace module | Create workspace via Databricks MWS API | 1 day |
| VPC module | Databricks-compatible VPC with endpoints | 0.5 days |
| Cross-account IAM | Databricks trust relationship pattern | 0.5 days |

---

## Security Considerations

### IAM Least Privilege

```mermaid
graph LR
    subgraph "Spacelift Role"
        SL[spacelift-deploy]
    end

    subgraph "Databricks Roles"
        CROSS[databricks-crossaccount]
        META[metastore-access]
        INST[instance-profile]
    end

    subgraph "Permissions"
        ADMIN[AdministratorAccess]
        EC2[EC2 Full Access]
        S3[S3 Bucket Access]
        STS[STS AssumeRole]
    end

    SL --> ADMIN
    CROSS --> EC2
    CROSS --> STS
    META --> S3
    INST --> S3
```

### Network Security

| Security Group | Inbound | Outbound | Purpose |
|----------------|---------|----------|---------|
| databricks-workspace | Self-reference | All | Cluster communication |
| vpc-endpoints | VPC CIDR | None | AWS service access |

### Data Encryption

- **S3**: Server-side encryption with KMS (SSE-KMS)
- **EBS**: Encrypted with AWS-managed keys
- **Secrets**: AWS Secrets Manager with KMS encryption
- **In-transit**: TLS 1.2+ for all connections

---

## Rollback Plan

If issues arise, resources can be destroyed in reverse order:

```bash
# 1. Remove Unity Catalog assignment
tofu destroy -target=databricks_metastore_assignment.this

# 2. Destroy workspace
tofu destroy -target=databricks_mws_workspaces.ctl_stage

# 3. Remove MWS configurations
tofu destroy -target=databricks_mws_networks.this
tofu destroy -target=databricks_mws_storage_configurations.this
tofu destroy -target=databricks_mws_credentials.this

# 4. Destroy AWS resources
tofu destroy -target=module.vpc
tofu destroy -target=aws_s3_bucket.root_storage
tofu destroy -target=aws_s3_bucket.metastore

# 5. Remove IAM roles (last, as other resources depend on them)
tofu destroy -target=aws_iam_role.databricks_cross_account
tofu destroy -target=aws_iam_role.unity_catalog_metastore
```

---

## Monitoring & Observability

### Recommended Dashboards

1. **Databricks Workspace Health**
   - Cluster utilization
   - Job success/failure rates
   - Unity Catalog query patterns

2. **AWS Infrastructure**
   - VPC flow logs
   - S3 bucket metrics
   - IAM role assumption events

3. **Cost Tracking**
   - Databricks DBU consumption
   - AWS resource costs by tag

---

## Next Steps

1. [ ] Review and approve this plan
2. [ ] Create Jira tickets for each phase
3. [ ] Request us-staging AWS account access if not available
4. [ ] Begin Phase 1: Bootstrap

---

## References

- [Databricks MWS API Documentation](https://docs.databricks.com/en/dev-tools/api/latest/account.html)
- [Unity Catalog Cross-Account Setup](https://docs.databricks.com/en/data-governance/unity-catalog/get-started.html)
- [Hermes Cross-Account Access Pattern](./cross-account-access.md)
- [Hermes Spacelift Management](./decisions/0002-managing-spacelift-stacks-with-terraform.md)

---

*Document Created: December 2024*
*Author: Data Engineering Team*
*Ticket: DATA-1429*
