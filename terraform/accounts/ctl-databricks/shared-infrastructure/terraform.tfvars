# terraform/accounts/ctl-databricks/shared-infrastructure/terraform.tfvars

# Two-run requirement for IAM role self-assuming
# Set to true for FIRST apply (creates role without self-reference)
# Set to false for SECOND apply (adds self-assuming trust policy)
# See README.md in terraform/spacelift/ctl-databricks/shared-infrastructure/ for details
first_run = false

# Databricks instance profile ARN for read access
# This should be the instance profile used by Databricks clusters
# You can get this from the Databricks workspace or use the ctl-dev workspace instance profile
databricks_instance_profile_arn = "arn:aws:iam::135624721198:role/ctl-external-contractors-us-east-1-limited-access"

# Databricks account ID for Unity Catalog External ID
# Get this from: databricks account list --profile accounts
databricks_account_id = "2d75495c-f726-4a26-92a0-4d969b1874be"

# Preprod redpanda dev S3 bucket name (preprod account: 533267194638)
redpanda_preprod_dev_bucket_name = "hermes-preprod-us-east-1-ctl-dev-redpanda-ingest-raw"

# Prod redpanda S3 bucket name (prod account: 471112657116)
redpanda_prod_bucket_name = "hermes-prod-us-east-1-ctl-prod-redpanda-ingest-raw"

# Two-run requirement for prod storage credential role
# Set to true for FIRST apply, then false for SECOND apply
first_run_prod = false

# Two-run requirement for redpanda-preprod storage credential role
# Set to true for FIRST apply, then false for SECOND apply
first_run_preprod_redpanda = false

# Two-run requirement for ctl-dev/ctl-external-contractors secrets service credential role
# Set to true for FIRST apply, then false for SECOND apply
first_run_dev_service_credentials = false

# Two-run requirement for ctl-prod secrets service credential role
# Set to true for FIRST apply, then false for SECOND apply
first_run_secrets_prod = false

# Chimera per-affiliate field-encryption KMS key ARNs
# The UC service credential role gets kms:Decrypt + kms:DescribeKey on these keys
# chimera-dev CTL affiliate (preprod account 533267194638, us-east-1)
chimera_field_encryption_key_arns = [
  "arn:aws:kms:us-east-1:533267194638:key/b5e6093d-7a9f-49a8-acaa-65d33dd4da88",
]

# Common tags
common_tags = {
  Project     = "hermes"
  Environment = "ctl-databricks"
  ManagedBy   = "terraform"
  Component   = "shared-infrastructure"
}

# ==============================================================================
# PRIVATE AI
# ==============================================================================

# Route53 hosted zone ID for ctl-dev.ctlinternal.org
# aws route53 list-hosted-zones-by-name --dns-name ctl-dev.ctlinternal.org \
#   --query 'HostedZones[0].Id'
private_ai_route53_zone_id = "Z007378410ZSC3KYI6Y4X"


# ctl-dev VPC ID
private_ai_vpc_id = "vpc-06bb6b96046657081"

# ctl-external-contractors VPC ID (origin of v4c traffic)
private_ai_contractors_vpc_id = "vpc-0631ee24c3fd2d14a"

# Two private subnets in different AZs within the ctl-dev VPC
private_ai_subnet_ids = {
  "node-a" = "subnet-0bcd02955639d0edd"
  "node-b" = "subnet-06ff7f615fb1193fc"
  "node-c" = "subnet-0bcd02955639d0edd" # us-east-1a (same subnet as node-a)
  "node-d" = "subnet-06ff7f615fb1193fc" # us-east-1b (same subnet as node-b)
  "node-e" = "subnet-0bcd02955639d0edd" # us-east-1a (same subnet as node-a)
  "node-f" = "subnet-06ff7f615fb1193fc" # us-east-1b (same subnet as node-b)
}

# Private Databricks/worker subnets in ctl-external-contractors
private_ai_contractors_private_subnet_ids = [
  "subnet-042737df5ffde146b",
  "subnet-0fd589699d3a1cc83",
]

# ECR registry hosting the privacy-private-ai image (account 905418297396)
# Cross-account pull required: EC2s in 135624721198 pull from 905418297396.
# The ECR repo policy in 905418297396 must grant ecr:GetDownloadUrlForLayer,
# ecr:BatchGetImage, ecr:BatchCheckLayerAvailability to the EC2 instance role
# in 135624721198 (privacy-ctl-databricks-private-ai-1-ec2 / -2-ec2).
private_ai_ecr_registry = "905418297396.dkr.ecr.us-east-1.amazonaws.com"

# Docker image tag to deploy — use git-commit-<sha> for a pinned version
# or branch-main for the latest main build
private_ai_image_tag = "branch-main"

# ==============================================================================
# PRIVATE AI GPU PROD
# ==============================================================================

# EKS VPC — GPU instances go into the same VPC as the existing EKS cluster.
# No new VPC peering needed; prod Databricks pipelines already route here.
private_ai_gpu_vpc_id = "vpc-03574976db8518e98"

# Three nodes across two subnets (EKS node group subnets).
# node-a and node-c share us-east-1a; node-b is in us-east-1b.
# The NLB uses distinct() on these values so it only spans the 2 unique subnets.
private_ai_gpu_subnet_ids = {
  "node-a" = "subnet-0d20cebd0e24acc7f"
  "node-b" = "subnet-0c186083a8567202d"
  "node-c" = "subnet-0d20cebd0e24acc7f"
}

# ECR repo name for the GPU image (shared registry: private_ai_ecr_registry).
private_ai_gpu_ecr_repo = "privacy-private-ai"

# Image currently running on EKS GPU nodes (confirmed from 2026-03-21 incident notes).
# The v4-gpu-text image does NOT have a license baked in — license is injected
# at runtime from Secrets Manager (same model as the EKS ConfigMap pai-license).
private_ai_gpu_image_tag = "v4-gpu-text"
