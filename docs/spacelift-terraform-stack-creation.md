# Managing Spacelift Stacks with Terraform
## Infrastructure-as-Code for Our IaC Platform

---

## 1. What is Spacelift?

### Overview
**Spacelift** is a CI/CD platform specifically designed for Infrastructure-as-Code (IaC). It acts as the orchestration layer between our code repository and AWS infra.

### Key Capabilities
- **Automated Deployments**: Automatically runs Terraform/OpenTofu when code changes
- **State Management**: Manages and secures Terraform state files
- **Access Control**: Fine-grained permissions for teams and resources
- **Drift Detection**: Monitors and alerts on infrastructure drift
- **Policy as Code**: Enforces compliance rules before deployment

### How It Works
```
┌─────────────┐         ┌─────────────┐         ┌─────────────┐
│   GitHub    │────────▶│  Spacelift  │────────▶│     AWS     │
│ (Code Repo) │         │   (CI/CD)   │         │ (Resources) │
└─────────────┘         └─────────────┘         └─────────────┘
                               │
                               ▼
                        ┌─────────────┐
                        │ Plan Review │
                        │  & Approve  │
                        └─────────────┘
```

**Flow:**
1. Developer pushes code to GitHub
2. Spacelift detects the change automatically
3. Spacelift runs `tofu/terragrunt plan` to preview changes
4. You review and approve the plan
5. Spacelift applies changes to AWS infrastructure

---

## 2. The Problem We Solved

### Challenge: Managing Spacelift Configuration
Initially, we created Spacelift stacks manually through the UI. This had some issues:

**Manual UI Configuration Issues:**
- Settings scattered across different UI screens
- No version control for stack configuration
- Hard to replicate setup across multiple AWS accounts
- No audit trail of configuration changes
- Easy to forget steps when setting up new environments
- Time-consuming to recreate if something breaks


### The Solution: Infrastructure-as-Code for Everything
**Use Terraform to manage Spacelift itself!**

Instead of clicking through the UI, we wrote Terraform code that defines how Spacelift stacks should be created and configured. To be clear - Infra team has been doing this already and with a lot of help from **Justin** and **Lucas**, we were able to set this up.

---

## 3. Our Solution: Terraform for Spacelift Stacks

### The Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                      HERMES REPOSITORY                        │
│                                                               │
│  ┌────────────────────────────────────────────────────────┐  │
│  │ terraform/bootstrap/<account>/                         │  │
│  │  ├── spacelift.tf  ◀── Creates IAM Role for Spacelift │  │
│  │  ├── s3.tf         ◀── Creates S3 bucket for state    │  │
│  │  └── kms.tf        ◀── Creates encryption keys        │  │
│  └────────────────────────────────────────────────────────┘  │
│                            │                                  │
│                            │ (Creates AWS Resources)          │
│                            ▼                                  │
│  ┌────────────────────────────────────────────────────────┐  │
│  │          AWS ACCOUNT (e.g., data-sandbox)             │  │
│  │  ┌──────────────────────────────────────────────────┐ │  │
│  │  │ IAM Role: hermes-data-sandbox-spacelift-deploy   │ │  │
│  │  │ S3 Bucket: hermes-data-sandbox-terraform-state   │ │  │
│  │  │ KMS Key: State encryption                        │ │  │
│  │  └──────────────────────────────────────────────────┘ │  │
│  └────────────────────────────────────────────────────────┘  │
│                            │                                  │
│                            │ (Role ARN used by)               │
│                            ▼                                  │
│  ┌────────────────────────────────────────────────────────┐  │
│  │ terraform/spacelift/<account>/                         │  │
│  │  ├── main.tf       ◀── Creates Spacelift Stack        │  │
│  │  ├── variables.tf  ◀── Configuration options          │  │
│  │  └── outputs.tf    ◀── Stack details                  │  │
│  └────────────────────────────────────────────────────────┘  │
│                            │                                  │
│                            │ (Creates Stack in)               │
│                            ▼                                  │
└──────────────────────────────────────────────────────────────┘
                             │
                             ▼
            ┌────────────────────────────────┐
            │      SPACELIFT PLATFORM        │
            │                                │
            │  ┌──────────────────────────┐  │
            │  │ Stack: hermes-data-      │  │
            │  │        sandbox           │  │
            │  │                          │  │
            │  │ • Branch: main           │  │
            │  │ • Project Root:          │  │
            │  │   terraform/accounts/    │  │
            │  │   data-sandbox/          │  │
            │  │ • AWS Integration:       │  │
            │  │   Uses IAM Role ────────┼──┼───┐
            │  └──────────────────────────┘  │   │
            └────────────────────────────────┘   │
                             │                   │
                             │ (Deploys to)      │
                             ▼                   │
            ┌────────────────────────────────┐   │
            │         AWS ACCOUNT            │   │
            │                                │   │
            │  ┌──────────────────────────┐  │   │
            │  │ EC2 Instances            │  │   │
            │  │ S3 Buckets               │◀─┼───┘
            │  │ Lambda Functions         │  │ (Assumes Role)
            │  │ RDS Databases            │  │
            │  │ VPCs                     │  │
            │  └──────────────────────────┘  │
            └────────────────────────────────┘
```

---

## 4. How We Implemented It

### Step 1: Bootstrap AWS Resources

**Location:** `terraform/bootstrap/data-sandbox/`

**What we created:**

```terraform
# spacelift.tf
resource "aws_iam_role" "spacelift_deploy" {
  name = "hermes-data-sandbox-spacelift-deploy"

  # Allow Spacelift to assume this role
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = {
        AWS = "arn:aws:iam::324880187172:root"  # Spacelift's AWS account
      }
      Action = "sts:AssumeRole"
      Condition = {
        StringLike = {
          "sts:ExternalId" = "CrisisTextLine@*"
        }
      }
    }]
  })
}

# Grant permissions to create AWS resources
resource "aws_iam_role_policy_attachment" "spacelift_deploy_admin" {
  role       = aws_iam_role.spacelift_deploy.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}
```

**Resources Created:**
- IAM Role that Spacelift can assume
- S3 bucket for storing Terraform state
- KMS keys for encryption
- Developer IAM role for local testing

---

### Step 2: Create Spacelift Stack with Terraform

**Location:** `terraform/spacelift/data-sandbox/`

**What we created:**

```terraform
# main.tf
resource "spacelift_stack" "hermes" {
  name        = "hermes-data-sandbox-dev"
  space_id    = "DataEng"
  description = "Infrastructure for Hermes Data Sandbox environment"

  # VCS Configuration
  repository   = "CrisisTextLine/hermes"
  branch       = "main"
  project_root = "terraform/accounts/data-sandbox"

  # Settings
  autodeploy            = false  # Manual approval required
  terraform_version     = "1.9.5"
  terraform_workflow_tool = "OPEN_TOFU"

  labels = ["environment:dev", "team:data-eng"]
}

# AWS Integration
resource "spacelift_aws_integration" "hermes" {
  name     = "hermes-data-sandbox-aws-integration"
  space_id = "DataEng"

  # Use the IAM role we created in Step 1
  role_arn = "arn:aws:iam::851725615284:role/hermes-data-sandbox-spacelift-deploy"
}

# Attach integration to stack
resource "spacelift_aws_integration_attachment" "hermes" {
  integration_id = spacelift_aws_integration.hermes.id
  stack_id       = spacelift_stack.hermes.id
  read           = true
  write          = true
}
```

---

### Step 3: The Complete Flow

```
┌─────────────────────────────────────────────────────────────┐
│ STEP 1: Bootstrap AWS (One-time per account)               │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  $ cd terraform/bootstrap/data-sandbox/                     │
│  $ tofu init                                                │
│  $ tofu apply                                               │
│                                                             │
│  ✓ Creates: IAM Role, S3 Bucket, KMS Keys                  │
│                                                             │
└─────────────────────────────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────────┐
│ STEP 2: Create API Credentials                             │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  1. Generate API key in Spacelift UI                        │
│  2. Store in AWS Secrets Manager:                           │
│     Secret: spacelift-data-eng-api-keys                     │
│     Format: {                                               │
│       "SPACELIFT_API_KEY_ID": "...",                        │
│       "SPACELIFT_API_KEY_SECRET": "..."                     │
│     }                                                       │
│                                                             │
└─────────────────────────────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────────┐
│ STEP 3: Create Spacelift Stack (One-time per account)      │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  $ export SPACELIFT_API_KEY_ID=$(aws secretsmanager ...)   │
│  $ export SPACELIFT_API_KEY_SECRET=$(aws secretsmanager...)│
│  $ cd terraform/spacelift/data-sandbox/                     │
│  $ tofu init                                                │
│  $ tofu apply                                               │
│                                                             │
│  ✓ Creates: Spacelift Stack + AWS Integration              │
│                                                             │
└─────────────────────────────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────────┐
│ STEP 4: Day-to-Day Usage                                   │
├─────────────────────────────────────────────────────────────┤
│                                                             │
│  $ cd terraform/accounts/data-sandbox/                      │
│  $ # Make changes to infrastructure code                    │
│  $ git add . && git commit -m "Add new resources"          │
│  $ git push                                                 │
│                                                             │
│  ┌───────────────────────────────────────────────────────┐ │
│  │ Spacelift automatically:                              │ │
│  │  1. Detects push to main branch                       │ │
│  │  2. Runs 'tofu plan'                                  │ │
│  │  3. Shows preview of changes                          │ │
│  │  4. Waits for your approval                           │ │
│  │  5. Runs 'tofu apply' when you click Confirm          │ │
│  └───────────────────────────────────────────────────────┘ │
│                                                             │
└─────────────────────────────────────────────────────────────┘
```

---

## 5. Connection Diagram: What Talks to What

```
┌──────────────────────────────────────────────────────────────────┐
│                         GITHUB REPOSITORY                         │
│                      CrisisTextLine/hermes                        │
│                                                                   │
│  terraform/                                                       │
│  ├── bootstrap/data-sandbox/        (1) Run locally with tofu   │
│  ├── spacelift/data-sandbox/        (2) Run locally with tofu   │
│  └── accounts/data-sandbox/         (3) Run by Spacelift        │
└──────────────────────────────────────────────────────────────────┘
         │                    │                        │
         │(1)                 │(2)                     │(3)
         │Creates             │Creates                 │Managed by
         │AWS Resources       │Spacelift Stack         │Spacelift
         ▼                    ▼                        │
┌─────────────────┐  ┌─────────────────────┐          │
│   AWS ACCOUNT   │  │   SPACELIFT UI      │          │
│ (851725615284)  │  │                     │          │
│                 │  │  Stack: hermes-     │          │
│  ┌───────────┐  │  │  data-sandbox-dev   │          │
│  │IAM Role:  │  │  │                     │          │
│  │spacelift- │◀─┼──┼──Uses for Auth──────┼──────────┤
│  │deploy     │  │  │                     │          │
│  └───────────┘  │  │  Monitors: main     │          │
│        │        │  │  branch in GitHub   │◀─────────┘
│  ┌─────▼─────┐  │  └─────────────────────┘     Watches for
│  │S3 Bucket: │  │            │                 changes
│  │terraform- │  │            │ Assumes role
│  │state      │  │            │ and deploys
│  └───────────┘  │            ▼
│                 │  ┌─────────────────────┐
│  Infrastructure │  │                     │
│  ┌───────────┐  │  │  Creates actual     │
│  │EC2, RDS,  │◀─┼──│  infrastructure:    │
│  │Lambda,    │  │  │  • VPCs             │
│  │VPC, etc.  │  │  │  • EC2 instances    │
│  └───────────┘  │  │  • Databases        │
└─────────────────┘  │  • Lambda functions │
                     └─────────────────────┘
```

**Authentication Flow:**
```
Spacelift Platform
      │
      │ (1) Needs to deploy to AWS
      │
      ▼
AWS STS (Security Token Service)
      │
      │ (2) "I want to assume this role"
      │     Role: hermes-data-sandbox-spacelift-deploy
      │
      ▼
IAM Role Checks:
      │
      │ (3) Is the requester from Spacelift's AWS account?
      │     ✓ Principal: arn:aws:iam::324880187172:root
      │
      │ (4) Does External ID match our organization?
      │     ✓ ExternalId: CrisisTextLine@*
      │
      ▼
Temporary Credentials Issued
      │
      │ (5) Spacelift gets temporary AWS credentials
      │     Valid for the deployment session
      │
      ▼
Spacelift deploys infrastructure using these credentials
```

---

## 6. Real Examples from Our Implementation

### Example 1: Data Sandbox Stack

**Configuration:** `terraform/spacelift/data-sandbox/terraform.tfvars`
```hcl
stack_name         = "hermes-data-sandbox-dev"
stack_description  = "Infrastructure for Hermes Data Sandbox environment"
space_id          = "DataEng"
repository        = "CrisisTextLine/hermes"
branch            = "main"
project_root      = "terraform/accounts/data-sandbox"
autodeploy        = false
terraform_version = "1.9.5"
aws_role_arn      = "arn:aws:iam::851725615284:role/hermes-data-sandbox-spacelift-deploy"
```

**Result:**
- Stack visible in Spacelift UI at: `https://crisistextline.app.spacelift.io`
- Automatically runs plans when we push to `main` branch
- Manages: VPCs, EC2 instances, S3 buckets, Lambda functions

### Example 2: CTL Databricks Wakanda Stack

**Configuration:** `terraform/spacelift/ctl-databricks/wakanda/ctl-external-contractors/`
```hcl
stack_name         = "wakanda-ctl-external-contractors"
stack_description  = "Databricks infrastructure for CTL external contractors"
space_id          = "wakanda"
repository        = "CrisisTextLine/hermes"
branch            = "main"
project_root      = "terraform/accounts/ctl-databricks/wakanda/ctl-external-contractors"
```

---

## 7. Benefits of This Approach

### Before vs. After Comparison

| Aspect | Manual UI Approach (Before) | Terraform Approach (After) |
|--------|----------------------------|---------------------------|
| **Setup Time** | 30+ minutes of clicking | `tofu apply` (2 minutes) |
| **Version Control** | None - settings in UI only | Full git history |
| **Replicability** | Document steps, hope for best | Copy folder, change vars, apply |
| **Audit Trail** | Limited Spacelift logs | Git commits + Terraform logs |
| **Team Knowledge** | Tribal knowledge | Code is documentation |
| **Disaster Recovery** | Recreate from memory/docs | Re-run Terraform |
| **Multi-Account** | Repeat manually for each | Systematic, repeatable process |
| **Configuration Drift** | Hard to detect | `terraform plan` shows drift |

### Key Benefits

#### 1. Version Control
```
✓ Every configuration change is in Git
✓ Can review history: "Why did we set autodeploy to false?"
✓ Can revert changes if needed
✓ Pull requests for infrastructure changes
```

#### 2. Repeatability
```
Creating a new environment is now:
  $ cp -r spacelift/data-sandbox spacelift/new-account
  $ # Edit variables
  $ tofu apply

Instead of:
  1. Log into Spacelift
  2. Click "New Stack"
  3. Remember all the settings
  4. Hope you didn't forget anything
```

#### 3. Self-Documenting
```
The code itself documents:
  • What IAM permissions Spacelift needs
  • Which branch it monitors
  • What AWS resources it can create
  • Integration configurations

No separate wiki needed!
```

#### 4. Disaster Recovery
```
If Spacelift stack gets deleted or corrupted:
  $ cd terraform/spacelift/data-sandbox
  $ tofu apply

Everything is recreated exactly as it was!
```

#### 5. Infrastructure as Code for IaC
```
We practice what we preach:
  • Infrastructure as Code for AWS ✓
  • Infrastructure as Code for Spacelift itself ✓
  • Everything is code, everything is versioned
  • No manual clicking anywhere
```

#### 6. Security & Compliance
```
✓ IAM roles defined in code (can be reviewed)
✓ Permissions are explicit and versioned
✓ External ID prevents confused deputy attacks
✓ Least privilege can be enforced via code review
```

#### 7. Scaling Across Teams & Accounts
```
As we add more AWS accounts:
  data-sandbox      ✓ Done
  ctl-databricks    ✓ Done
  production        → Copy & customize
  staging           → Copy & customize

Each takes minutes, not hours
```

---

## 8. Lessons Learned

### What Worked Well
1. **Terraform Provider for Spacelift**: The `spacelift-io/spacelift` provider works great
2. **S3 Backend**: Using S3 for Terraform state from the start prevents migration pain
3. **Separate Bootstrap Step**: Having a clear bootstrap process makes dependencies obvious
4. **Documentation in Code**: Comments in `.tf` files serve as documentation

### Challenges We Faced
1. **Provider Authentication**:
   - Terraform providers can't use data sources for credentials
   - Solution: Environment variables from Secrets Manager

2. **Circular Dependencies**:
   - Can't create Spacelift stack before IAM role exists
   - Solution: Two-step process (bootstrap first, then Spacelift stack)

3. **Testing Changes**:
   - Hard to test Spacelift changes without affecting production
   - Solution: Use separate Spacelift spaces for testing

---

## 9. Summary

### What We Built
We created a system where **Terraform manages Spacelift**, which in turn manages our AWS infrastructure.

```
Terraform Code (in Git)
       ↓
Creates Spacelift Stacks
       ↓
Spacelift Deploys Infrastructure
       ↓
AWS Resources
```

### Why It Matters
1. **Everything is code** - No manual configuration
2. **Repeatable** - Scale to many accounts easily
3. **Auditable** - Full history in Git
4. **Recoverable** - Disaster recovery is just `tofu/terragrunt apply`
5. **Team-friendly** - Anyone can understand the setup from the code

