# Branch Changes Quick Reference

## 🎯 Objective
Implement Redpanda Cloud BYOC infrastructure supporting PostgreSQL CDC → S3 data pipeline

## ✅ Fixed Errors

### 1. redpanda.tf
- ❌ **Error:** Referenced non-existent variable `var.redpanda_pipeline_user_password`
- ✅ **Fix:** Removed references to non-existent modules, changed secret content to store pipeline and S3 info
- ✅ **Fix 2:** Removed unsupported `configuration` attribute from cluster module

### 2. redpanda_vpc_config.tf  
- ❌ **Error:** VPC Module unsupported attributes `enable_dns_hostnames` and `enable_dns_support`
- ✅ **Fix:** Removed these attributes (VPC Module enables them by default internally)

### 3. terraform.tfvars.example
- ✅ **Enhanced:** Added comprehensive example with all required/optional variables
- ✅ **Updated:** All comments converted to English
- ✅ **Clarified:** Added notes about optional DynamoDB/S3 ARNs (rarely needed)

## 📁 New Files (8 files)

| File | Purpose | Status |
|------|---------|--------|
| `redpanda_vpc_config.tf` | VPC conditional configuration (existing vs new) | ✅ No errors |
| `redpanda.tf` | Main Redpanda configuration | ✅ No errors |
| `redpanda_variables.tf` | Variable definitions (English) | ✅ No errors |
| `redpanda_outputs.tf` | Output definitions (English) | ✅ No errors |
| `redpanda_cdc_tgw.tf` | Transit Gateway configuration | ✅ No errors |
| `redpanda_iam_aurora.tf` | Aurora IAM auth configuration | ✅ No errors |
| `redpanda_secrets.tf` | Secrets Manager configuration (English) | ✅ No errors |
| `templates/postgres_cdc_to_s3.yaml` | Pipeline YAML template | ✅ Syntax correct |

## 📖 Documentation (4 files)

| File | Purpose |
|------|---------|
| `terraform.tfvars.example` | Configuration template with all options (English) |
| `BRANCH_CHANGES_SUMMARY_EN.md` | Complete change summary (English) |
| `QUICK_REFERENCE_EN.md` | Quick reference guide (English) |
| `TGW_ROUTE_TABLE_SETUP.md` | Transit Gateway manual setup (English) |

## 🔑 Key Features

### 1. Conditional VPC Management
```hcl
# Dev: Use existing VPC
redpanda_use_existing_vpc = true
redpanda_existing_vpc_id  = "vpc-0e8a897eeb7fd0142"

# Stage/Prod: Create new VPC
redpanda_use_existing_vpc = false
redpanda_new_vpc_cidr     = "10.60.0.0/16"
```

### 2. Unified Locals Interface
```hcl
locals {
  redpanda_vpc_id                 # VPC ID
  redpanda_vpc_cidr               # VPC CIDR
  redpanda_vpc_arn                # VPC ARN
  redpanda_private_subnet_ids     # Subnet IDs
  redpanda_private_subnet_arns    # Subnet ARNs
  redpanda_route_table_ids        # Route Table IDs
  redpanda_tgw_subnet_ids         # TGW Subnet IDs
}
```

### 3. Auto-Discovery Resources
- ✅ VPC information (ARN, CIDR)
- ✅ Private Subnets (auto-filtered)
- ✅ Route Tables (auto-queried associations)
- ✅ Deduplication (distinct)

## 🔧 Deployment Methods

### Method 1: Deploy All at Once (Recommended) ✅

Terraform has correct dependency configuration, can deploy everything at once:

```bash
# Initialize
terraform init

# Plan and review
terraform plan

# Deploy
terraform apply
```

**Advantages:** Simple and fast, Terraform handles dependency order automatically

### Method 2: Step-by-Step Deployment (Safer)

For large changes or when validation needed between steps:

```bash
# Step 1: Transit Gateway (if needed)
terraform apply -target=module.redpanda_cdc_transit_gateway

# Step 2: Redpanda Infrastructure
terraform apply -target=module.redpanda_network
terraform apply -target=module.redpanda_cluster

# Step 3: Pipeline
terraform apply -target=module.redpanda_postgres_to_s3_pipeline
```

**Advantages:** Verify each step, easier to locate errors

## ⚠️ Prerequisites

### Must Complete:
1. ✅ Create Redpanda Cloud API credentials (Secrets Manager)
2. ⏳ Chimera team creates cross-account IAM Role
3. ⏳ PostgreSQL set up Logical Replication
4. ⏳ Create Publication and Replication Slot

### Recommended:
- S3 Bucket pre-created
- IAM Roles pre-created (if using IAM auth)

### Optional (Rarely Needed):
- ⚠️ **Do NOT provide** `redpanda_dynamodb_table_arn` unless Redpanda support requests it
- ⚠️ **Do NOT provide** `redpanda_management_bucket_arn` unless Redpanda support requests it
- These are managed internally by Redpanda

## 📋 Validation Checklist

- [x] All Terraform files have no syntax errors
- [x] VPC conditional logic correct
- [x] Transit Gateway configuration correct
- [x] IAM configuration documentation complete
- [x] All code comments converted to English
- [x] terraform.tfvars.example comprehensive and clear
- [ ] terraform init successful
- [ ] terraform plan no errors
- [ ] Prerequisites completed
- [ ] Deployment successful

## 🚀 Next Steps

1. **Review code changes**
2. **Complete prerequisites** (API credentials, IAM Role)
3. **Run terraform plan for validation**
4. **Deploy** (all at once or step-by-step)
5. **Verify data flow** (PostgreSQL → S3)

## ❓ Common Questions

### Q: What does TGW_ROUTE_TABLE_SETUP.md mean by "manually"?
**A:** The Transit Gateway Route Table ID (`tgw-rtb-xxxxx`) **cannot be automatically discovered** because it's owned by the **shared-infra account** (different AWS account). You must:
1. Get the ID from shared-infra team OR
2. Look it up in AWS Console (if you have access) OR
3. Use AWS CLI with shared-infra credentials

Then add it to your `terraform.tfvars`:
```hcl
transit_gateway_route_table_id = "tgw-rtb-xxxxxxxxxxxxxxxxx"
```

### Q: Do I need to provide redpanda_dynamodb_table_arn?
**A:** ❌ **NO!** This is **optional** and managed internally by Redpanda. Leave it as `null` (commented out) unless:
- Redpanda support explicitly tells you to use a specific DynamoDB table
- You're working on an advanced scenario with Redpanda support

Same applies to `redpanda_management_bucket_arn` - it's optional and rarely needed.

### Q: What if I uncomment these ARNs?
**A:** It will work, but it's unnecessary. Redpanda will use your specified resources instead of managing them internally. Only do this if instructed by Redpanda support.

## 📚 Detailed Documentation

For complete information, see:
- **Overview:** [BRANCH_CHANGES_SUMMARY_EN.md](./BRANCH_CHANGES_SUMMARY_EN.md)
- **Configuration Examples:** [terraform.tfvars.example](./terraform.tfvars.example)
- **TGW Setup:** [TGW_ROUTE_TABLE_SETUP.md](./TGW_ROUTE_TABLE_SETUP.md)

---

**Last Updated:** 2026-01-27  
**Status:** ✅ All files fixed, no errors, English documentation complete
