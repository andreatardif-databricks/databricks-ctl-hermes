variable "name" {
  description = "IAM role name. Required when create_role is true."
  type        = string
  default     = null
}

variable "path" {
  description = "The path to the role. For more information about paths, see IAM Identifiers in the IAM User Guide. Example: /cicd/"
  type        = string
  default     = "/"
}

variable "create_role" {
  description = "Whether to create a new IAM role. If false, use existing_role_name to attach policies to an existing role."
  type        = bool
  default     = true
}

variable "existing_role_name" {
  description = "Name of an existing IAM role to attach policies to. Only used when create_role is false."
  type        = string
  default     = null
}

variable "assumable_role_arns" {
  description = "List of role ARNs that can assume this role"
  type        = list(string)
  default     = []
}

variable "policy_arns" {
  description = "Map of policy names to IAM policy ARNs to attach to the role. Use map with static keys to support unknown values."
  type        = map(string)
  default     = {}
}

variable "inline_policies" {
  description = "Map of inline policy names to policy documents (JSON). Use for role-specific policies that shouldn't be reused across multiple roles."
  type        = map(string)
  default     = {}
}

variable "tags" {
  description = "Tags to apply to the IAM role"
  type        = map(string)
  default     = {}
}

variable "assume_role_policy_json" {
  description = "Custom assume role policy JSON. If provided, this will be merged with assumable_role_arns. Use this for service principals or custom trust policies."
  type        = string
  default     = null
}

variable "max_session_duration" {
  description = "Maximum session duration (in seconds) for the IAM role. Default is 3600 (1 hour). Max is 43200 (12 hours)."
  type        = number
  default     = 3600
}

variable "instance_profile" {
  description = "Whether to create an IAM instance profile for this role (required for EC2 instances)"
  type        = bool
  default     = false
}
