# Terraform Infrastructure Design: Bootstrap-First Approach

## Overview

This document explains the Terraform infrastructure design for the Hermes project, showcasing a bootstrap-first approach that follows industry best practices for state management, security, and scalability.

## Table of Contents

1. [Bootstrapping Strategy](#1-bootstrapping-strategy)
2. [Role-Based Deployment Architecture](#2-role-based-deployment-architecture)
3. [Backend Configuration for Environment Deployments](#3-backend-configuration-for-environment-deployments)
4. [File Structure and Extensibility](#4-file-structure-and-extensibility)
5. [Module Organization](#5-module-organization)
6. [Key Design Decisions](#6-key-design-decisions)
7. [Industry Best Practices Alignment](#7-industry-best-practices-alignment)
8. [Future Improvements](#8-future-improvements)

---

## 1. Bootstrapping Strategy

### The Bootstrap Problem

Every Terraform infrastructure faces a fundamental chicken-and-egg problem: How do you store Terraform state when Terraform itself needs to create the storage infrastructure?

### Our Solution: Local Bootstrap State

```
terraform/
├── bootstrap/           # Creates foundational resources
│   └── data-sandbox/
│       ├── main.tf      # S3 bucket + DynamoDB table + IAM role
│       ├── terraform.tfstate  # Stored LOCALLY (not in S3)
│       └── variables.tf
└── environments/        # Uses remote state (S3 + DynamoDB)
    └── data-sandbox/
        ├── backend.tf   # Points to bootstrapped S3/DynamoDB
        └── main.tf
```

### What Bootstrap Creates

The bootstrap process creates three critical resources:

1. **S3 Bucket for State Storage**
   - Versioning enabled for state history
   - Server-side encryption (AES256 or KMS)
   - Public access blocked
   - Lifecycle rules for cost optimization

2. **DynamoDB Table for State Locking**
   - Prevents concurrent Terraform runs
   - Uses `LockID` as the hash key
   - Point-in-time recovery enabled
   - Pay-per-request billing mode

3. **IAM Role for Future Deployments**
   - Allows secure cross-account and CI/CD access
   - Supports both local development and GitHub Actions
   - Principle of least privilege (configurable)

### Key Bootstrap Files

```hcl
# terraform/bootstrap/data-sandbox/main.tf
terraform {
  # No backend block - uses local state
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

# S3 bucket for Terraform state
resource "aws_s3_bucket" "terraform_state" {
  bucket = "${var.project_name}-${var.environment}-terraform-state"
  # ... security configurations
}

# DynamoDB table for state locking
resource "aws_dynamodb_table" "terraform_locks" {
  name         = "${var.project_name}-${var.environment}-terraform-locks"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"
  # ... configuration
}
```

---

## 2. Role-Based Deployment Architecture

### IAM Role Creation

The bootstrap process creates a deployment role that serves as the security boundary for all infrastructure operations:

```hcl
# IAM role for Terraform deployments
resource "aws_iam_role" "terraform_deploy" {
  name = "${var.project_name}-${var.environment}-terraform-deploy"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # Allow current user/role to assume this role
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          AWS = data.aws_caller_identity.current.arn
        }
      },
      {
        # Allow GitHub Actions via OIDC
        Action = "sts:AssumeRoleWithWebIdentity"
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github[0].arn
        }
        Condition = {
          StringLike = {
            "token.actions.githubusercontent.com:sub" = "repo:${var.github_repo}:*"
          }
        }
      }
    ]
  })
}
```

### Security Benefits

1. **Separation of Concerns**: Bootstrap uses local state, environments use remote state
2. **Role-Based Access**: All deployments go through a controlled IAM role
3. **OIDC Integration**: Secure GitHub Actions integration without long-lived credentials
4. **Audit Trail**: All actions are logged and traceable

---

## 3. Backend Configuration for Environment Deployments

### Remote State Configuration

Once bootstrap is complete, all environment deployments use the created infrastructure:

```hcl
# terraform/environments/data-sandbox/backend.tf
terraform {
  backend "s3" {
    bucket         = "hermes-data-sandbox-terraform-state"
    key            = "data-sandbox/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "hermes-data-sandbox-terraform-locks"
    role_arn       = "arn:aws:iam::851725615284:role/hermes-data-sandbox-terraform-deploy"
  }
}
```

### State Management Flow

```mermaid
graph TD
    A[Bootstrap Run] --> B[Creates S3 Bucket]
    A --> C[Creates DynamoDB Table]
    A --> D[Creates IAM Role]
    B --> E[Environment Deployments]
    C --> E
    D --> E
    E --> F[Remote State in S3]
    E --> G[State Locking via DynamoDB]
    E --> H[Role-based Security]
```

---

## 4. File Structure and Extensibility

### Current Structure

```
terraform/
├── bootstrap/                    # Bootstrap infrastructure
│   └── data-sandbox/
│       ├── main.tf              # Resource definitions
│       ├── variables.tf         # Input variables
│       ├── outputs.tf           # Output values
│       ├── terraform.tfvars     # Variable values
│       └── terraform.tfstate    # Local state file
├── environments/                 # Environment-specific deployments
│   ├── data-sandbox/
│   │   ├── backend.tf           # Remote state configuration
│   │   ├── data.tf              # Data sources
│   │   ├── locals.tf            # Local values
│   │   ├── main.tf              # Module calls
│   │   └── variables.tf         # Environment variables
│   └── modules/                 # Reusable modules
│       ├── compute/             # EC2, ECS, Lambda resources
│       ├── iam/                 # IAM roles and policies
│       │   ├── chimera-cross-account.tf
│       │   └── variables.tf
│       └── storage/             # S3, RDS, DynamoDB resources
```

### Extensibility Patterns

#### Adding New Environments

1. **Create Bootstrap**: `terraform/bootstrap/new-env/`
2. **Run Bootstrap**: Creates state management infrastructure
3. **Create Environment**: `terraform/environments/new-env/`
4. **Configure Backend**: Point to bootstrapped resources

#### Adding New Modules

```
terraform/environments/modules/
├── networking/          # VPC, subnets, security groups
├── monitoring/          # CloudWatch, alerting
├── data-pipeline/       # Databricks, ETL resources
└── security/            # WAF, GuardDuty, Config
```

#### Environment Promotion Pattern

```
data-sandbox → ctl-staging → ctl-databricks
     ↓              ↓             ↓
  Local dev    Integration    Production
```

---

## 5. Module Organization

### Standard Module Structure

Each module follows a consistent pattern:

```
modules/iam/
├── main.tf              # Resource definitions
├── variables.tf         # Input variables
├── outputs.tf           # Output values
├── versions.tf          # Provider requirements
└── README.md            # Module documentation
```

### File Purposes

| File | Purpose | Example Content |
|------|---------|-----------------|
| `main.tf` | Primary resource definitions | `resource "aws_iam_role" "example"` |
| `variables.tf` | Input parameters | `variable "account_id" { type = string }` |
| `outputs.tf` | Return values | `output "role_arn" { value = aws_iam_role.example.arn }` |
| `versions.tf` | Provider constraints | `terraform { required_providers { aws = "~> 5.0" } }` |
| `data.tf` | Data source queries | `data "aws_caller_identity" "current"` |
| `locals.tf` | Computed values | `locals { account_id = data.aws_caller_identity.current.account_id }` |

### Module Example: IAM Cross-Account Access

```hcl
# modules/iam/chimera-cross-account.tf
resource "aws_iam_role" "chimera_access_role" {
  name = "chimera-cross-account-access"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${var.account_id}:root"
        }
      }
    ]
  })
}
```

---

## 6. Key Design Decisions

### 1. Bootstrap-First Approach
- **Decision**: Create state management infrastructure before environment deployments
- **Benefit**: Eliminates circular dependencies and provides secure state management
- **Trade-off**: Requires manual bootstrap for each environment

### 2. Role-Based Security Model
- **Decision**: All deployments assume a specific IAM role
- **Benefit**: Centralized permission management and audit trail
- **Trade-off**: Additional complexity in CI/CD setup

### 3. Modular Architecture
- **Decision**: Separate modules by function (IAM, compute, storage)
- **Benefit**: Reusability, testing, and maintenance
- **Trade-off**: Increased file count and complexity

### 4. Environment Isolation
- **Decision**: Separate directories and state files per environment
- **Benefit**: Change isolation and independent deployment
- **Trade-off**: Some configuration duplication

---

## 7. Industry Best Practices Alignment

### ✅ Current Implementations

1. **Remote State Management**: S3 backend with DynamoDB locking
2. **State Encryption**: Server-side encryption enabled
3. **Version Control**: All Terraform code in Git
4. **Modular Design**: Reusable modules with clear interfaces
5. **Role-Based Access**: IAM roles for deployment security
6. **OIDC Integration**: Secure CI/CD without long-lived credentials

### ✅ Security Best Practices

1. **Principle of Least Privilege**: Configurable IAM permissions
2. **State Locking**: Prevents concurrent modifications
3. **Encryption at Rest**: KMS or AES256 encryption
4. **Public Access Blocking**: S3 bucket security configurations
5. **Cross-Account Access**: Secure role assumption patterns

### ✅ Operational Excellence

1. **Consistent Naming**: Standardized resource naming conventions
2. **Tagging Strategy**: Common tags for resource management
3. **Documentation**: Clear README and inline comments
4. **Validation**: Input validation for critical variables

---

## 8. Future Improvements

### Short-term Enhancements

1. **Terraform Cloud/Enterprise**
   - Centralized state management
   - Policy-as-code enforcement
   - Cost estimation and drift detection

2. **Enhanced Modules**
   ```
   modules/
   ├── networking/     # VPC, subnets, NAT gateways
   ├── monitoring/     # CloudWatch, X-Ray, alerting
   ├── security/       # WAF, GuardDuty, Config rules
   └── data-platform/  # Databricks, Glue, Redshift
   ```

3. **Automated Testing**
   - Unit tests with `terraform validate`
   - Integration tests with Terratest
   - Security scanning with tfsec/checkov

### Medium-term Roadmap

1. **Multi-Region Support**
   ```hcl
   # Support for disaster recovery and compliance
   provider "aws" {
     alias  = "primary"
     region = "us-east-1"
   }
   
   provider "aws" {
     alias  = "dr"
     region = "us-west-2"
   }
   ```

2. **GitOps Integration**
   - Automatic plan generation on PRs
   - Approval workflows for production
   - Slack/Teams notifications

3. **Cost Optimization**
   - Resource rightsizing recommendations
   - Automated cleanup of unused resources
   - Budget alerts and cost allocation tags

### Long-term Vision

1. **Service Catalog Integration**
   - Self-service infrastructure provisioning
   - Approved patterns and templates
   - Compliance automation

2. **Policy as Code**
   - Open Policy Agent (OPA) integration
   - Custom validation rules
   - Automated compliance reporting

3. **Infrastructure as Code Maturity**
   - Immutable infrastructure patterns
   - Blue-green deployment strategies
   - Canary releases for infrastructure changes

---

## Conclusion

This Terraform infrastructure design demonstrates a mature, security-first approach to infrastructure management. The bootstrap-first strategy solves the fundamental state management problem while establishing secure, scalable patterns for multi-environment deployments.

Key strengths:
- **Security**: Role-based access with OIDC integration
- **Scalability**: Modular design supports growth
- **Maintainability**: Clear structure and documentation
- **Compliance**: Follows AWS and Terraform best practices

The foundation is solid for scaling to additional environments and expanding the module library as the data engineering platform grows.
