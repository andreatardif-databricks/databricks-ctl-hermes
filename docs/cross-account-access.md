
# Cross-Account Database Access Implementation

## Overview

This document outlines the implementation of secure cross-account access from the **data-sandbox account (851725615284)** to the **Chimera PostgreSQL database** in the production environment, using IAM database authentication and cross-account role assumption.

## Implementation Status

✅ **Deployed and Tested**: Cross-account database access is fully implemented and operational

- **Source Account**: data-sandbox (851725615284)
- **Target Database**: Chimera PostgreSQL cluster 
- **Database Endpoint**: `shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com`
- **Database User**: `chimera_data_eng_ro` (read-only with IAM authentication)
- **External ID**: `hermes-sandbox-chimera-access`

## Architecture

### Security Flow
```mermaid
sequenceDiagram
    participant DS as Data Sandbox Account
    participant AWS as AWS STS
    participant CR as Chimera Role
    participant RDS as Chimera PostgreSQL
    
    DS->>AWS: AssumeRole with External ID
    AWS->>AWS: Validate Account ID & External ID
    AWS->>CR: Grant temporary credentials
    CR->>RDS: Generate DB auth token
    RDS->>DS: Return temporary token (15 min)
    DS->>RDS: Connect using token as password
```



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

### File Structure
```
terraform/
├── accounts/
│   └── data-sandbox/              # Main infrastructure configuration
│       ├── main.tf                # Combines Estuary + Chimera functionality
│       ├── variables.tf           # Configuration variables
│       └── terraform.tfvars       # Environment-specific values
└── modules/
    ├── iam/
    │   └── chimera_cross_account_db.tf  # Cross-account IAM role
    └── database/
        ├── main.tf                # Database connection module
        ├── outputs.tf             # Connection scripts and templates
        └── variables.tf           # Database configuration
```

### 1. **IAM Module**: `terraform/accounts/modules/iam/chimera_cross_account_db.tf`
```hcl
# Cross-account database access role in data-sandbox account
resource "aws_iam_role" "chimera_db_access" {
  name = "hermes-data-sandbox-chimera-db-access"
  
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = ["ec2.amazonaws.com", "ecs-tasks.amazonaws.com", "lambda.amazonaws.com"]
        }
        Action = "sts:AssumeRole"
      },
      {
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
        }
        Action = "sts:AssumeRole"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.chimera_external_id
          }
        }
      }
    ]
  })
}

# Policy for cross-account role assumption and database access
resource "aws_iam_policy" "chimera_db_policy" {
  name = "hermes-data-sandbox-chimera-db-policy"
  
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRole"
        Resource = "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
        Condition = {
          StringEquals = {
            "sts:ExternalId" = var.chimera_external_id
          }
        }
      }
    ]
  })
}
```

### 2. **Database Module**: `terraform/accounts/modules/database/main.tf`
```hcl
# Database connection configuration
variable "chimera_account_id" {
  description = "Chimera AWS account ID"
  type        = string
  default     = "533267194638"
}

variable "chimera_db_endpoint" {
  description = "Chimera database endpoint"
  type        = string
  default     = "shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
}

variable "chimera_db_user" {
  description = "Chimera database user"
  type        = string
  default     = "chimera_data_eng_ro"
}

variable "chimera_external_id" {
  description = "External ID for cross-account access"
  type        = string
  default     = "hermes-sandbox-chimera-access"
}
```

### 3. **Main Configuration**: `terraform/accounts/data-sandbox/main.tf`
```hcl
# Combine Estuary and Chimera functionality
module "iam" {
  source = "../modules/iam"
  
  chimera_external_id = var.chimera_external_id
}

module "chimera_database" {
  source = "../modules/database"
  
  chimera_account_id  = var.chimera_account_id
  chimera_db_endpoint = var.chimera_db_endpoint
  chimera_db_user     = var.chimera_db_user
  chimera_external_id = var.chimera_external_id
}
```

## Testing and Usage

### Automated Testing

A test script is provided to validate the cross-account database connection:

```bash
# From the repository root
./scripts/test_chimera_connection.sh
```

**Prerequisites:**
- `jq` (JSON processor)
- `psql` (PostgreSQL client): `brew install postgresql`
- AWS CLI configured with data-sandbox access

### Manual Testing

#### 1. **Connection Script (Generated by Terraform)**
```bash
#!/bin/bash
# Auto-generated connection script from Terraform outputs

CROSS_ACCOUNT_ROLE_ARN="arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
EXTERNAL_ID="hermes-sandbox-chimera-access"
DB_ENDPOINT="shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
DB_USER="chimera_data_eng_ro"

# Assume cross-account role
TEMP_CREDS=$(aws sts assume-role \
    --role-arn "$CROSS_ACCOUNT_ROLE_ARN" \
    --role-session-name "hermes-db-access-$(date +%s)" \
    --external-id "$EXTERNAL_ID" \
    --region us-east-1 \
    --output json)

# Extract credentials
export AWS_ACCESS_KEY_ID=$(echo "$TEMP_CREDS" | jq -r '.Credentials.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SessionToken')

# Generate database auth token
DB_TOKEN=$(aws rds generate-db-auth-token \
    --hostname "$DB_ENDPOINT" \
    --port 5432 \
    --region us-east-1 \
    --username "$DB_USER")

# Connect to database
PGPASSWORD="$DB_TOKEN" psql \
    --host="$DB_ENDPOINT" \
    --port=5432 \
    --username="$DB_USER" \
    --dbname=chimera \
    --command="SELECT current_user, current_database(), version();"
```

#### 2. **Python Integration (Generated Template)**
```python
from chimera_db_connection import ChimeraDBConnection

# Initialize connection manager
db = ChimeraDBConnection()

# Test connection
if db.test_connection():
    print("✅ Database connection successful!")
    
    # Example query
    with db.get_connection() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT table_name FROM information_schema.tables WHERE table_schema = 'public' LIMIT 10")
            tables = cur.fetchall()
            for table in tables:
                print(f"Table: {table[0]}")
else:
    print("❌ Connection failed")
```

## Deployment Process

### 1. **Prerequisites**
- OpenTofu/Terraform installed
- AWS credentials configured for data-sandbox account
- Data-sandbox bootstrap infrastructure deployed

### 2. **Deployment Steps**
```bash
# Navigate to data-sandbox configuration
cd terraform/accounts/data-sandbox

# Initialize OpenTofu with remote S3 backend
tofu init

# Plan changes
tofu plan

# Apply infrastructure
tofu apply

# Verify outputs
tofu output chimera_connection_info
```

### 3. **Verification Commands**
```bash
# Test connection using the provided script
./scripts/test_chimera_connection.sh

# Verify IAM role in data-sandbox account
aws iam get-role --role-name hermes-data-sandbox-chimera-db-access

# Check terraform outputs for connection details
tofu output chimera_connection_script
```

### 4. **Generated Artifacts**

After successful deployment, Terraform generates:

- **Connection Script**: Ready-to-use bash script for database access
- **Python Class**: Complete ChimeraDBConnection class for application integration
- **Connection Info**: JSON object with all connection parameters
- **Role ARNs**: IAM role ARNs for both data-sandbox and cross-account access

## File Locations

### Infrastructure Code
- **Main Config**: `terraform/accounts/data-sandbox/main.tf`
- **IAM Module**: `terraform/accounts/modules/iam/chimera_cross_account_db.tf`
- **Database Module**: `terraform/accounts/modules/database/`
- **Variables**: `terraform/accounts/data-sandbox/terraform.tfvars`

### Generated Scripts
- **Test Script**: `scripts/test_chimera_connection.sh`
- **Connection Script**: Generated via `tofu output chimera_connection_script`
- **Python Module**: Generated via `tofu output chimera_python_connection_code`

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
# Navigate to the deployment directory
cd terraform/accounts/data-sandbox

# Remove specific Chimera resources
tofu destroy --target=module.chimera_database
tofu destroy --target=module.iam.aws_iam_role.chimera_db_access
tofu destroy --target=module.iam.aws_iam_policy.chimera_db_policy

# Or remove the entire module references from main.tf
# Then run: tofu apply
```

## Troubleshooting

### Common Issues

#### 1. **Role Assumption Failures**
```bash
# Error: "User is not authorized to perform: sts:AssumeRole"
# Solution: Verify AWS credentials and account access

aws sts get-caller-identity
aws iam list-roles --query 'Roles[?RoleName==`hermes-data-sandbox-chimera-db-access`]'
```

#### 2. **Database Connection Failures**
```bash
# Error: "could not connect to server"
# Check network connectivity and endpoint
nslookup shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com

# Error: "authentication failed"
# Verify auth token generation
aws rds generate-db-auth-token --hostname <endpoint> --port 5432 --username chimera_data_eng_ro
```

#### 3. **External ID Mismatch**
```bash
# Error: "ExternalId validation failed"
# Verify external ID in both accounts matches
tofu output chimera_connection_info | jq '.external_id'
```

### Debug Commands
```bash
# Check deployed infrastructure
tofu show | grep chimera

# Validate configuration
tofu validate

# Get detailed connection info
tofu output -json chimera_connection_info | jq .

# Test individual components
aws sts assume-role --role-arn "$(tofu output -raw chimera_connection_info | jq -r '.cross_account_role_arn')" --role-session-name test --external-id "$(tofu output -raw chimera_connection_info | jq -r '.external_id')"
```

## Future Enhancements

### 🔮 **Potential Improvements**
1. **Multi-environment support**: Extend to staging/production
2. **Additional databases**: Support other RDS instances  
3. **Enhanced monitoring**: CloudWatch dashboards for access patterns
4. **Automated testing**: CI/CD integration for connection validation
5. **Network restrictions**: VPC-based access controls
6. **Connection pooling**: Application-level connection management

---

*Implemented: September 22, 2025*  
*Branch: `chimera-cross-account-clean`*  
*Environment: data-sandbox (851725615284)*  
*Status: ✅ Deployed and Tested*
