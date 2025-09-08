
# Cross-Account RDS Access Implementation

## Overview

This document outlines the implementation of secure cross-account access to the Chimera PostgreSQL database, allowing the data-sandbox account (851725615284) to connect to RDS resources in the preprod environment using IAM database authentication.

## Implementation Screenshot

![Cross-Account Access Implementation](./images/cross-account-implementation.png "Screenshot of the cross-account access implementation")

## Architecture Diagram



## Security Model

### 1. **Cross-Account Role Assumption**
```mermaid
sequenceDiagram
    participant DS as Data Sandbox
    participant AWS as AWS STS
    participant Role as Cross-Account Role
    participant RDS as PostgreSQL RDS
    
    DS->>AWS: AssumeRole with External ID
    AWS->>AWS: Validate Account ID & External ID
    AWS->>Role: Grant temporary credentials
    Role->>RDS: Generate DB auth token
    RDS->>DS: Return temporary token (15 min)
    DS->>RDS: Connect using token as password
```

### 2. **Security Controls**

| Control | Implementation | Purpose |
|---------|----------------|---------|
| **Account Restriction** | `"AWS": "arn:aws:iam::851725615284:root"` | Only data-sandbox account can assume |
| **External ID** | `"sts:ExternalId": "hermes-sandbox-chimera-access"` | Prevents confused deputy attacks |
| **Least Privilege** | Limited to RDS describe + specific DB connect | Minimal required permissions |
| **Token Expiration** | 15-minute auth tokens | Automatic credential rotation |
| **Database User** | Read-only user with IAM authentication | No password storage required |

## Implementation Details

### Files Modified

#### 1. **Terraform Module**: `terraform/logicalgroups/chimera/cross.account.iam.tf`
```hcl
# Cross-account access role
resource "aws_iam_role" "chimera_cross_account_rds_access" {
  name = "${var.environment}-chimera-cross-account-rds-access"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${var.cross_account_id}:root"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.cross_account_external_id
          }
        }
      }
    ]
  })
}

# RDS access policy
resource "aws_iam_policy" "chimera_cross_account_rds_policy" {
  name        = "${var.environment}-chimera-cross-account-rds-policy"
  description = "Policy for cross-account RDS access"
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "rds:DescribeDBInstances",
          "rds:DescribeDBClusters"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "rds-db:connect"
        ]
        Resource = "arn:aws:rds-db:${local.aws_region}:${local.account_id}:dbuser:${var.db_instance_id}/${var.db_username}"
      }
    ]
  })
}
```

#### 2. **Terragrunt Configuration**: `modules/ctl/preprod/us-east-1/chimera-dev/terragrunt.hcl`
```hcl
inputs = {
  # Cross-account access configuration
  cross_account_id          = "851725615284"  # data-sandbox
  cross_account_external_id = "hermes-sandbox-chimera-access"
  db_instance_id           = "shared-chimera-dev-backend"
  db_username              = "chimera_data_eng_ro"
}
```

#### 3. **Variable Definitions**: `terraform/logicalgroups/chimera/variables.tf`
```hcl
variable "cross_account_id" {
  description = "AWS account ID for cross-account access"
  type        = string
}

variable "cross_account_external_id" {
  description = "External ID for cross-account role assumption"
  type        = string
}

variable "db_instance_id" {
  description = "RDS database instance ID"
  type        = string
}

variable "db_username" {
  description = "Database username for RDS connection"
  type        = string
}
```

## Database Setup

### PostgreSQL Configuration
```sql
-- Create IAM-authenticated user
CREATE USER chimera_data_eng_ro;

-- Enable IAM authentication
GRANT rds_iam TO chimera_data_eng_ro;

-- Grant database permissions
GRANT CONNECT ON DATABASE your_database_name TO chimera_data_eng_ro;
GRANT USAGE ON SCHEMA public TO chimera_data_eng_ro;
GRANT SELECT ON ALL TABLES IN SCHEMA public TO chimera_data_eng_ro;
```

## Usage Examples (if you really want to!)

### **AWS CLI Example**
```bash
# Assume role
aws sts assume-role \
  --role-arn "arn:aws:iam::PREPROD-ACCOUNT:role/dev-chimera-cross-account-rds-access" \
  --role-session-name "data-sandbox-session" \
  --external-id "hermes-sandbox-chimera-access"

# Export credentials (from assume-role output)
export AWS_ACCESS_KEY_ID="..."
export AWS_SECRET_ACCESS_KEY="..."
export AWS_SESSION_TOKEN="..."

# Generate auth token
aws rds generate-db-auth-token \
  --hostname shared-chimera-dev-backend.cluster-ro-xxx.us-east-1.rds.amazonaws.com \
  --port 5432 \
  --username chimera_data_eng_ro
```

## Deployment Process

### 1. **Prerequisites**
- Terragrunt/OpenTofu installed
- AWS credentials configured for preprod account
- Dependencies applied (essential, web_acls, container-registry, shared-infra)

### 2. **Deployment Steps**
```bash
# Navigate to chimera-dev module
cd modules/ctl/preprod/us-east-1/chimera-dev

# Initialize Terragrunt
terragrunt init

# Plan changes
terragrunt plan

# Apply changes
terragrunt apply
```

### 3. **Verification**
```bash
# Verify role creation
aws iam get-role --role-name dev-chimera-cross-account-rds-access

# Verify policy attachment
aws iam list-attached-role-policies --role-name dev-chimera-cross-account-rds-access
```

## Benefits

### 🔐 **Security**
- **No shared passwords**: Uses temporary IAM tokens
- **External ID protection**: Prevents confused deputy attacks
- **Least privilege**: Minimal required permissions
- **Audit trail**: All access logged in CloudTrail

### 🚀 **Operational**
- **Self-service**: Data team can access without manual coordination
- **Automated rotation**: Tokens expire automatically
- **Centralized management**: IAM-based access control
- **Cross-account isolation**: Clear separation of concerns

### 💰 **Cost-Effective**
- **No additional infrastructure**: Uses existing AWS services
- **Minimal maintenance**: No password rotation processes
- **Scalable**: Can be extended to other accounts/databases

## Security Considerations

### ✅ **Implemented Safeguards**
- External ID prevents unauthorized role assumption
- Specific database user with read-only permissions
- Resource-specific ARN in IAM policy
- Time-limited authentication tokens

### ⚠️ **Monitoring Recommendations**
- Monitor CloudTrail for AssumeRole events
- Set up alerts for failed authentication attempts
- Regular review of database access logs
- Periodic audit of IAM role usage

## Rollback Plan

If issues arise, the implementation can be safely removed:

```bash
# Remove the cross-account IAM resources
terragrunt destroy --target=aws_iam_role.chimera_cross_account_rds_access
terragrunt destroy --target=aws_iam_policy.chimera_cross_account_rds_policy
terragrunt destroy --target=aws_iam_role_policy_attachment.chimera_cross_account_rds_attachment
```

## Future Enhancements

### 🔮 **Potential Improvements**
1. **Multi-environment support**: Extend to staging/production
2. **Additional accounts**: Support more cross-account scenarios
3. **Enhanced monitoring**: Custom CloudWatch dashboards
4. **Automated user management**: Terraform-managed database users
5. **Network restrictions**: VPC-based access controls


---

*Worked on: September 8, 2025*  
*Branch: `feature/cross-account-role`*  
*Environment: CTL Preprod*
