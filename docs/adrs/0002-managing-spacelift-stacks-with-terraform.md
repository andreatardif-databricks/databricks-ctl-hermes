---
id: 2
title: "Managing Spacelift Stacks with Terraform"
description: "Use Terraform to manage Spacelift stack configuration itself, enabling repeatable, version-controlled IaC platform management."
status: accepted
author: Akbar Pasha
tags:
  - infrastructure
  - terraform
  - spacelift
---

# Managing Spacelift Stacks with Terraform

## Context and Problem Statement

We needed to migrate our Spacelift stack from native state management to S3-based state management. However, Spacelift doesn't provide an easy way to make this switch - we had to delete and recreate the stack. This raised a bigger question: how do we manage our Spacelift infrastructure in a repeatable, version-controlled way that scales across multiple AWS accounts?

## The Idea: Manage Spacelift WITH Terraform

Instead of clicking through the Spacelift UI to create stacks, we use **Terraform to create and manage Spacelift stacks**. Yep, we use Infrastructure-as-Code to manage our IaC platform itself!

### Traditional Approach (What We Were Doing)
```
1. Click through Spacelift UI to create a stack
2. Configure AWS integration manually
3. If something breaks, figure out what settings were used
```

### New Approach (Infrastructure-as-Code for Everything)
```
1. Write Terraform code once that describes how to create a Spacelift stack
2. Run `tofu apply` to create the stack, in bootstrap part of the repo
3. All settings are in version control
4. Need to apply to a new account? Copy the folder, change a few variables, apply again
5. Create a new stack? Similar approach
```

## The Bootstrap Process (Step-by-Step)

For **each AWS account** (like `data-sandbox`, and future accounts like `ctl-databricks`), we have a complete bootstrap process:

```
terraform/
├── bootstrap/<account-name>/
│   └── main.tf          # Creates IAM roles, S3 buckets for Terraform state
├── spacelift/<account-name>/
│   ├── main.tf          # Creates Spacelift stack that manages the account
│   ├── variables.tf
│   └── outputs.tf
└── accounts/<account-name>/
    └── main.tf          # Actual infrastructure for the account
```

### What Gets Created During Bootstrap

**Step 1: AWS Resources** (in `bootstrap/<account>/main.tf`)
- ✅ **S3 Bucket**: Stores Terraform state files
- ✅ **IAM Role (Spacelift)**: Allows Spacelift to deploy infrastructure
- ✅ **IAM Role (Developer)**: Allows data engineers to deploy locally

**Step 2: Spacelift Stack** (in `spacelift/<account>/main.tf`)
- ✅ **Spacelift Stack**: The actual stack in Spacelift UI
- ✅ **AWS Integration**: Connects Spacelift to AWS using the IAM role
- ✅ **Configuration**: Branch tracking, autodeploy settings, labels


### Initial Setup (One-Time per Account)

```bash
# 1. Bootstrap AWS resources
cd terraform/bootstrap/data-sandbox/
tofu init
tofu apply
# ✅ Creates: IAM roles, S3 bucket, KMS keys

# 2. Create Spacelift API credentials in Secrets Manager
# Store as JSON with keys: SPACELIFT_API_KEY_ID and SPACELIFT_API_KEY_SECRET
# Secret name: spacelift-data-eng-api-keys

# 3. Bootstrap Spacelift stack
cd ../../spacelift/data-sandbox/
tofu init
tofu apply
# ✅ Creates: Spacelift stack, AWS integration (credentials pulled from Secrets Manager)
```

### Day-to-Day Work (Using the Stack)

```bash
# Make infrastructure changes
cd terraform/accounts/data-sandbox/
# Edit main.tf, add resources, etc.

# Push to GitHub
git add .
git commit -m "Add new S3 bnucket"
git push

# Spacelift automatically:
# - Detects the push
# - Runs tofu plan
# - Shows you the changes
# - You click "Confirm" to apply (or set autodeploy)
```

## Migration Path

### From Existing Stacks
If you have stacks already created in the UI:
1. Create the Terraform configuration (we've done this)
2. Import existing stacks: `tofu import spacelift_stack.name <stack-id>`
3. Now manage everything via code

### For New Accounts
Just run the bootstrap process - everything gets created fresh!

## Real-World Example: Data Sandbox

We just set this up for `data-sandbox`:

**Location**: `terraform/spacelift/data-sandbox/`

**What it creates**:
- Stack Name: `hermes-data-sandbox-dev`
- Space: `DataEng`
- Tracks: `main` branch
- Project Root: `terraform/accounts/data-sandbox`
- AWS Role: `arn:aws:iam::851725615284:role/hermes-data-sandbox-spacelift-deploy`

**To create the stack**:
```bash
cd terraform/spacelift/data-sandbox/
tofu init && tofu apply
```

## Benefits Summary

| Old Way (UI) | New Way (Terraform) |
|-------------|---------------------|
| Manual clicking | Code + `terraform apply` |
| Settings scattered | All in version control |
| Hard to replicate | Copy folder, change vars |
| No history | Full git history |
| Easy to forget steps | Documented in code |
| Per-stack management | Manage multiple stacks at scale |
