# terraform/accounts/data-sandbox/variables.tf
variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "terraform_role_arn" {
  description = "IAM role ARN for Terraform to assume (developer read-only for local, spacelift-deploy for CI/CD)"
  type        = string
  default     = "arn:aws:iam::851725615284:role/hermes-data-sandbox-developer-readonly"
}

variable "project_name" {
  description = "Project name"
  type        = string
  default     = "hermes"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "data-sandbox"
}

variable "estuary_account_id" {
  description = "Estuary's AWS account ID"
  type        = string
  #TODO get this from Estuary documentation or support
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    Owner       = "data-eng-team"
    Purpose     = "hermes-data-sandbox"
    CostCenter  = "engineering"
  }
}

# ==============================================================================
# CHIMERA CROSS-ACCOUNT DATABASE ACCESS VARIABLES
# ==============================================================================

variable "chimera_account_id" {
  description = "AWS Account ID where the chimera database resides"
  type        = string
  default     = "" 
}

variable "chimera_environment" {
  description = "Environment name in chimera account (e.g., 'dev', 'preprod')"
  type        = string
  default     = "dev"
}

variable "chimera_database_name" {
  description = "Name of the chimera database to connect to"
  type        = string
  default     = "chimera"
}

variable "chimera_database_user" {
  description = "Database user for read-only access to chimera"
  type        = string
  default     = "chimera_data_eng_ro"
}

variable "chimera_external_id" {
  description = "External ID for secure cross-account access to chimera database"
  type        = string
  default     = "hermes-sandbox-chimera-access"
}

variable "chimera_db_endpoint" {
  description = "Chimera database endpoint URL"
  type        = string
  default     = "shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
}
variable "estuary_external_id" {
  description = "External ID for Estuary cross-account role assumption"
  type        = string
  default     = null
}

# ==============================================================================
# ESTUARY DATA-PLANE INTEGRATION VARIABLES
# ==============================================================================

variable "estuary_data_plane_user_arn" {
  description = "ARN of the Estuary data plane user"
  type        = string
  default     = "arn:aws:iam::770785070253:user/data-planes/data-plane-rk506u2nf99vadu5"
}

variable "estuary_flow_user_arn" {
  description = "ARN of the Estuary flow user"
  type        = string
  default     = "arn:aws:iam::789740162118:user/flow-aws"
}

variable "estuary_oidc_issuer_url" {
  description = "Estuary OIDC issuer URL for web identity federation"
  type        = string
  default     = "https://estuary.dev/254173918aebab9c.dp.estuary-data.com/"
}

variable "estuary_oidc_thumbprints" {
  description = "Thumbprints for the Estuary OIDC provider"
  type        = list(string)
  default = [
    "6938fd4d98bab03faadb97b34396831e3780aea1",
    "1c58a3a8518e8759bf075b76b750d4f2df264fcd"
  ]
}

variable "estuary_oidc_condition_key" {
  description = "OIDC condition key for Estuary authentication"
  type        = string
  default     = "estuary.dev/254173918aebab9c.dp.estuary-data.com/"
}

variable "estuary_oidc_subject_condition" {
  description = "OIDC subject condition for Estuary authentication"
  type        = string
  default     = "Crisis_Text_Line/*"
}