# terraform/accounts/data-sandbox/variables.tf
variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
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

# ==============================================================================
# JMETER EC2 INSTANCE VARIABLES
# ==============================================================================

variable "jmeter_vpc_id" {
  description = "VPC ID where JMeter EC2 instance will be created"
  type        = string
  default     = "vpc-0fce19f1498175ae7"  # Default VPC in data-sandbox
}

variable "jmeter_subnet_id" {
  description = "Subnet ID where JMeter EC2 instance will be created (public subnet)"
  type        = string
  default     = "subnet-0a200eb7006fa08c4"  # us-east-1a public subnet
}

variable "jmeter_instance_type" {
  description = "EC2 instance type for JMeter"
  type        = string
  default     = "t3.medium"
}

variable "jmeter_key_name" {
  description = "SSH key pair name for JMeter EC2 access"
  type        = string
  default     = "ec2-user-key"
}

variable "jmeter_allowed_ssh_cidr_blocks" {
  description = "CIDR blocks allowed to SSH into JMeter instance"
  type        = list(string)
  default     = ["0.0.0.0/0"]  # WARNING: Restrict this to your IP in production
}

# Aurora RDS Configuration
variable "aurora_security_group_id" {
  description = "Security group ID of Aurora RDS cluster"
  type        = string
  default     = "sg-00bbb15def666c8b6"
}

variable "aurora_endpoint" {
  description = "Aurora RDS cluster endpoint"
  type        = string
  default     = "aurora-synth-pg.cluster-cpg2y6wyivzu.us-east-1.rds.amazonaws.com"
}

variable "aurora_port" {
  description = "Aurora RDS port"
  type        = number
  default     = 5432
}

variable "aurora_database_name" {
  description = "Database name in Aurora cluster"
  type        = string
  default     = "postgres"
}

variable "aurora_username" {
  description = "Master username for Aurora cluster"
  type        = string
  default     = "app_user"
}

# ==============================================================================
# EKS CONFIGURATION
# ==============================================================================

variable "eks_vpc_id" {
  description = "VPC ID where EKS cluster will be created"
  type        = string
  default     = "vpc-0fce19f1498175ae7"  # Default VPC in data-sandbox
}

variable "eks_subnet_ids" {
  description = "List of subnet IDs for EKS cluster (must be in at least 2 AZs)"
  type        = list(string)
  default = [
    "subnet-0a200eb7006fa08c4",  # us-east-1a
    "subnet-04c6d5bb80a9c6d37",  # us-east-1b
  ]
}

variable "eks_cluster_version" {
  description = "Kubernetes version for EKS cluster"
  type        = string
  default     = "1.30"
}

variable "eks_endpoint_public_access" {
  description = "Enable public API server endpoint"
  type        = bool
  default     = true
}

variable "eks_endpoint_private_access" {
  description = "Enable private API server endpoint"
  type        = bool
  default     = true
}

variable "eks_endpoint_public_access_cidrs" {
  description = "CIDR blocks allowed to access the public API server endpoint"
  type        = list(string)
  default     = ["0.0.0.0/0"]  # WARNING: Restrict this in production
}

variable "eks_node_groups" {
  description = "EKS managed node group configurations"
  type = map(object({
    desired_size   = number
    min_size       = number
    max_size       = number
    instance_types = list(string)
    capacity_type  = string
    disk_size      = number
    labels         = map(string)
    taints = list(object({
      key    = string
      value  = string
      effect = string
    }))
  }))
  default = {
    airbyte = {
      desired_size   = 2
      min_size       = 1
      max_size       = 4
      instance_types = ["t3.large"]
      capacity_type  = "ON_DEMAND"
      disk_size      = 50
      labels         = { workload = "airbyte" }
      taints         = []
    }
  }
}