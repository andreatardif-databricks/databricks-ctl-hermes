# ==============================================================================
# VARIABLES - Flexible EC2 Instance Module
# ==============================================================================

# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "project_name" {
  description = "Name of the project"
  type        = string
}

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
}

variable "instance_name" {
  description = "Name identifier for the EC2 instance (used in resource naming)"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where EC2 instance will be created"
  type        = string
}

variable "subnet_id" {
  description = "Subnet ID where EC2 instance will be created"
  type        = string
}

# ==============================================================================
# OPTIONAL VARIABLES - GENERAL
# ==============================================================================

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = null
}

variable "purpose" {
  description = "Purpose tag value for the instance"
  type        = string
  default     = "general-purpose"
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "additional_tags" {
  description = "Additional tags specific to this instance"
  type        = map(string)
  default     = {}
}

# ==============================================================================
# EC2 INSTANCE CONFIGURATION
# ==============================================================================

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.medium"
}

variable "ami_id" {
  description = "AMI ID to use for the instance (if null, uses latest Amazon Linux 2023)"
  type        = string
  default     = null
}

variable "ami_filter" {
  description = "Custom AMI filter (overrides default Amazon Linux 2023 filter)"
  type = object({
    owners = list(string)
    filters = list(object({
      name   = string
      values = list(string)
    }))
  })
  default = null
}

variable "key_name" {
  description = "SSH key pair name for EC2 access (optional)"
  type        = string
  default     = null
}

variable "associate_public_ip" {
  description = "Associate a public IP address with the instance"
  type        = bool
  default     = false
}

variable "enable_detailed_monitoring" {
  description = "Enable detailed CloudWatch monitoring"
  type        = bool
  default     = true
}

variable "ebs_optimized" {
  description = "Enable EBS optimization"
  type        = bool
  default     = null  # Auto-determined based on instance type
}

variable "root_volume_size" {
  description = "Size of root volume in GB"
  type        = number
  default     = 30
}

variable "root_volume_type" {
  description = "Type of root volume (gp3, gp2, io1, io2, st1, sc1)"
  type        = string
  default     = "gp3"
}

variable "root_volume_encrypted" {
  description = "Enable encryption for root volume"
  type        = bool
  default     = true
}

variable "root_volume_kms_key_id" {
  description = "KMS key ID for root volume encryption (if null, uses default AWS managed key)"
  type        = string
  default     = null
}

variable "disable_api_termination" {
  description = "Enable EC2 Instance Termination Protection"
  type        = bool
  default     = false
}

variable "instance_metadata_options" {
  description = "Customize the metadata options for the instance"
  type = object({
    http_endpoint               = optional(string, "enabled")
    http_tokens                 = optional(string, "required")
    http_put_response_hop_limit = optional(number, 1)
    instance_metadata_tags      = optional(string, "enabled")
  })
  default = {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "enabled"
  }
}

# ==============================================================================
# USER DATA CONFIGURATION
# ==============================================================================

variable "user_data_template_path" {
  description = "Path to user data template file (relative to root module or absolute). Use with user_data_template_vars."
  type        = string
  default     = null
}

variable "user_data_template_vars" {
  description = "Variables to pass to user data template"
  type        = map(any)
  default     = {}
}

variable "user_data_base64" {
  description = "Base64 encoded user data (alternative to template). Takes precedence over template."
  type        = string
  default     = null
}

variable "user_data_replace_on_change" {
  description = "Replace instance when user data changes"
  type        = bool
  default     = false
}

# ==============================================================================
# SECURITY GROUP CONFIGURATION
# ==============================================================================

variable "create_security_group" {
  description = "Whether to create a new security group"
  type        = bool
  default     = true
}

variable "security_group_ids" {
  description = "List of existing security group IDs (used when create_security_group is false)"
  type        = list(string)
  default     = []
}

variable "security_group_name" {
  description = "Name for the security group (if null, uses project_name-environment-instance_name-ec2)"
  type        = string
  default     = null
}

variable "security_group_description" {
  description = "Description for the security group"
  type        = string
  default     = "Security group for EC2 instance"
}

variable "security_group_ingress_rules" {
  description = "List of ingress rules for the security group"
  type = list(object({
    from_port                = number
    to_port                  = number
    protocol                 = string
    cidr_blocks              = optional(list(string))
    ipv6_cidr_blocks         = optional(list(string))
    source_security_group_id = optional(string)
    description              = string
  }))
  default = []
}

variable "security_group_egress_rules" {
  description = "List of egress rules for the security group"
  type = list(object({
    from_port                     = number
    to_port                       = number
    protocol                      = string
    cidr_blocks                   = optional(list(string))
    ipv6_cidr_blocks              = optional(list(string))
    destination_security_group_id = optional(string)
    description                   = string
  }))
  default = [{
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }]
}

# ==============================================================================
# DATABASE CONFIGURATION (OPTIONAL)
# ==============================================================================

variable "database_config" {
  description = "Optional database connection configuration. Adds security group rule to allow connection."
  type = object({
    security_group_id = string
    port              = number
  })
  default = null
}

# ==============================================================================
# IAM CONFIGURATION
# ==============================================================================

variable "create_iam_instance_profile" {
  description = "Whether to create IAM instance profile"
  type        = bool
  default     = true
}

variable "iam_instance_profile_arn" {
  description = "ARN of existing IAM instance profile (used when create_iam_instance_profile is false)"
  type        = string
  default     = null
}

variable "iam_role_name" {
  description = "Name for the IAM role (if null, uses project_name-environment-instance_name-ec2)"
  type        = string
  default     = null
}

variable "iam_role_description" {
  description = "Description for the IAM role"
  type        = string
  default     = "IAM role for EC2 instance"
}

variable "enable_ssm" {
  description = "Enable AWS Systems Manager (SSM) access by attaching AmazonSSMManagedInstanceCore policy"
  type        = bool
  default     = true
}

variable "additional_iam_policy_arns" {
  description = "List of additional IAM policy ARNs to attach to the role"
  type        = list(string)
  default     = []
}

variable "custom_iam_policy_json" {
  description = "Custom IAM policy document in JSON format (inline policy)"
  type        = string
  default     = null
}

variable "custom_iam_policy_name" {
  description = "Name for the custom inline IAM policy"
  type        = string
  default     = "custom-policy"
}
