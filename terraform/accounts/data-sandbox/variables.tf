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
    Owner      = "data-eng-team"
    Purpose    = "hermes-data-sandbox"
    CostCenter = "engineering"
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

variable "transit_gateway_route_table_id" {
  description = "Transit Gateway Route Table ID for chimera connectivity (managed by shared-infra account). Set to null to skip route table association."
  type        = string
  default     = null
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
  default     = "vpc-0fce19f1498175ae7" # Default VPC in data-sandbox
}

variable "jmeter_subnet_id" {
  description = "Subnet ID where JMeter EC2 instance will be created (public subnet)"
  type        = string
  default     = "subnet-0a200eb7006fa08c4" # us-east-1a public subnet
}

variable "jmeter_instance_type" {
  description = "EC2 instance type for JMeter"
  type        = string
  default     = "t3.xlarge"
}

variable "jmeter_key_name" {
  description = "SSH key pair name for JMeter EC2 access"
  type        = string
  default     = "ec2-user-key"
}

variable "jmeter_allowed_ssh_cidr_blocks" {
  description = "CIDR blocks allowed to SSH into test EC2 instances. Never use 0.0.0.0/0."
  type        = list(string)
  default     = [] # No default - must be explicitly set if EC2 instances are recreated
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
# JMETER CHIMERA EC2 INSTANCE VARIABLES
# ==============================================================================

variable "jmeter_chimera_db_user" {
  description = "Database user for JMeter Chimera access (password-based auth)"
  type        = string
  default     = "synthetic_data_eng_rw"
}

variable "jmeter_chimera_secret_name" {
  description = "Secrets Manager secret name for JMeter Chimera database credentials"
  type        = string
  default     = "chimera-dev/db-user/synthetic_data_eng_rw"
}

variable "jmeter_chimera_secret_arns" {
  description = "List of Secrets Manager secret ARNs for JMeter Chimera access"
  type        = list(string)
  default = [
    "arn:aws:secretsmanager:us-east-1:533267194638:secret:chimera-dev/db-user/synthetic_data_eng_rw-*"
  ]
}

variable "jmeter_chimera_kms_key_arns" {
  description = "List of KMS key ARNs used to encrypt the Chimera secrets (for cross-account access)"
  type        = list(string)
  default = [
    "arn:aws:kms:us-east-1:533267194638:key/*"
  ]
}
