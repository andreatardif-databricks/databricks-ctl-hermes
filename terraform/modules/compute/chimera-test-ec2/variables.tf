# ==============================================================================
# CHIMERA TEST EC2 MODULE VARIABLES
# ==============================================================================

variable "project_name" {
  description = "Project name"
  type        = string
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

# ==============================================================================
# NETWORK CONFIGURATION
# ==============================================================================

variable "vpc_id" {
  description = "VPC ID where the EC2 instance will be deployed"
  type        = string
}

variable "subnet_id" {
  description = "Subnet ID where the EC2 instance will be deployed (should be private subnet)"
  type        = string
}

variable "allowed_ssh_cidr_blocks" {
  description = "CIDR blocks allowed to SSH to the instance"
  type        = list(string)
  default     = ["0.0.0.0/0"] # Default to anywhere - restrict this in production!
}

# ==============================================================================
# EC2 CONFIGURATION
# ==============================================================================

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.small"
}

variable "key_name" {
  description = "Name of the SSH key pair to use for the instance"
  type        = string
}

variable "root_volume_size" {
  description = "Size of the root volume in GB"
  type        = number
  default     = 30
}

# ==============================================================================
# CHIMERA DATABASE CONFIGURATION
# ==============================================================================

variable "chimera_account_id" {
  description = "Chimera AWS account ID"
  type        = string
}

variable "chimera_environment" {
  description = "Chimera environment (dev, stg, prod)"
  type        = string
}

variable "chimera_db_endpoint" {
  description = "Chimera database endpoint"
  type        = string
}

variable "chimera_db_name" {
  description = "Chimera database name"
  type        = string
}

variable "chimera_db_user" {
  description = "Chimera database user"
  type        = string
}

variable "chimera_external_id" {
  description = "External ID for cross-account role assumption"
  type        = string
  sensitive   = true
}

variable "cross_account_role_arn" {
  description = "ARN of the cross-account IAM role to assume for database access"
  type        = string
}

# ==============================================================================
# SECRETS MANAGER CONFIGURATION (for password-auth users)
# ==============================================================================

variable "secrets_manager_secret_arns" {
  description = "List of Secrets Manager secret ARNs to allow access to (for password-auth users)"
  type        = list(string)
  default     = []
}

variable "secrets_manager_kms_key_arns" {
  description = "List of KMS key ARNs used to encrypt the secrets (for cross-account access)"
  type        = list(string)
  default     = []
}

variable "enable_password_auth" {
  description = "Enable password-based authentication (in addition to IAM auth)"
  type        = bool
  default     = false
}

variable "password_auth_secret_name" {
  description = "Secrets Manager secret name for password-based database credentials"
  type        = string
  default     = ""
}

variable "password_auth_db_user" {
  description = "Database username for password-based authentication"
  type        = string
  default     = ""
}

# ==============================================================================
# JMETER CONFIGURATION
# ==============================================================================

variable "install_jmeter" {
  description = "Install JMeter and PostgreSQL JDBC driver for load testing"
  type        = bool
  default     = false
}
