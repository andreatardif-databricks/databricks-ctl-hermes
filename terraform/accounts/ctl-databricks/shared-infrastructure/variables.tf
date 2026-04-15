# terraform/accounts/ctl-databricks/shared-infrastructure/variables.tf

variable "aws_region" {
  type        = string
  description = "AWS region for resources"
  default     = "us-east-1"
}

variable "redpanda_bucket_name" {
  type        = string
  description = "Name of the S3 bucket for Redpanda data ingestion"
  default     = "data-sandbox-redpanda-ingest-raw"
}

variable "data_sandbox_account_id" {
  type        = string
  description = "AWS account ID for data-sandbox"
  default     = "851725615284"
}

variable "redpanda_role_arn" {
  type        = string
  description = "ARN of the Redpanda IAM role in data-sandbox account"
  default     = "arn:aws:iam::851725615284:role/redpanda-cloud-storage-manager-d3s1m116d6ke8a40a370"
}

variable "databricks_instance_profile_arn" {
  type        = string
  description = "ARN of the Databricks instance profile role for read access"
  # This will need to be provided - can be from ctl-dev or ctl-external-contractors workspace
  # Example: "arn:aws:iam::135624721198:role/databricks-instance-profile"
}

variable "databricks_account_id" {
  type        = string
  description = "Databricks account ID for External ID in Unity Catalog trust policies"
  # Get this from: databricks account list --profile accounts
}

variable "first_run" {
  type        = bool
  description = "Set to true for initial creation (excludes self-assuming trust). Set to false after first apply to enable self-assuming trust policy (required by Unity Catalog). Currently gates: chimera-kms service credential."
  default     = false
}

variable "first_run_preprod_redpanda" {
  type        = bool
  description = "Set to true for initial creation of the redpanda-preprod storage credential role (excludes self-assuming trust). Set to false after first apply."
  default     = false
}

variable "redpanda_preprod_dev_bucket_name" {
  type        = string
  description = "Name of the S3 bucket for Redpanda dev data ingestion in the preprod account (533267194638)"
}

variable "redpanda_prod_bucket_name" {
  type        = string
  description = "Name of the S3 bucket for Redpanda prod data ingestion in the prod account (471112657116)"
}

variable "first_run_prod" {
  type        = bool
  description = "Set to true for initial creation of the prod storage credential role (excludes self-assuming trust). Set to false after first apply."
  default     = false
}

variable "first_run_secrets_prod" {
  type        = bool
  description = "Set to true for initial creation of the ctl-prod secrets service credential role (excludes self-assuming trust). Set to false after first apply."
  default     = false
}

variable "first_run_dev_service_credentials" {
  type        = bool
  description = "Set to true for initial creation of the ctl-dev/ctl-external-contractors secrets service credential role (excludes self-assuming trust). Set to false after first apply."
  default     = false
}

variable "chimera_field_encryption_key_arns" {
  description = "List of KMS key ARNs for Chimera per-affiliate field-encryption keys. The UC service credential role will be granted kms:Decrypt + kms:DescribeKey on these keys with ABAC tag conditions."
  type        = list(string)
  default     = []
}

variable "common_tags" {
  type        = map(string)
  description = "Common tags to apply to all resources"
  default = {
    Project     = "hermes"
    Environment = "ctl-databricks"
    ManagedBy   = "terraform"
  }
}

# ==============================================================================
# PRIVATE AI VARIABLES
# ==============================================================================

variable "private_ai_route53_zone_id" {
  type        = string
  description = "Route53 hosted zone ID for ctl-dev.ctlinternal.org"
}


variable "private_ai_vpc_id" {
  type        = string
  description = "VPC ID for the ctl-dev workspace (hosts the shared Private AI service)"
}

variable "private_ai_contractors_vpc_id" {
  type        = string
  description = "VPC ID for the ctl-external-contractors workspace (origin of v4c traffic)"
}

variable "private_ai_subnet_ids" {
  type        = map(string)
  description = "Map of node name → subnet ID for EC2 instances and NLB (e.g. { \"node-a\" = \"subnet-xxx\", \"node-b\" = \"subnet-yyy\" })"
}

variable "private_ai_contractors_private_subnet_ids" {
  type        = list(string)
  description = "Private subnet IDs in the ctl-external-contractors VPC that need reciprocal routes to the shared Private AI service"
}

variable "private_ai_ecr_registry" {
  type        = string
  description = "ECR registry hostname (e.g. 135624721198.dkr.ecr.us-east-1.amazonaws.com)"
}

variable "private_ai_image_tag" {
  type        = string
  description = "Docker image tag to deploy for Private AI (CPU dev service)"
  default     = "latest"
}

# ==============================================================================
# PRIVATE AI GPU PROD VARIABLES
# ==============================================================================

variable "private_ai_gpu_vpc_id" {
  type        = string
  description = "VPC ID hosting the GPU prod service (currently the EKS VPC: vpc-03574976db8518e98)"
}

variable "private_ai_gpu_subnet_ids" {
  type        = map(string)
  description = "Map of node name → subnet ID for GPU EC2 instances (e.g. { \"node-a\" = \"subnet-xxx\", ... })"
}

variable "private_ai_gpu_ecr_repo" {
  type        = string
  description = "ECR repository name for the GPU Private AI image (within private_ai_ecr_registry)"
  default     = "privacy-private-ai"
}

variable "private_ai_gpu_image_tag" {
  type        = string
  description = "Docker image tag to deploy on GPU prod instances. Use the existing ECR tag — no rebuild needed for migration."
}
