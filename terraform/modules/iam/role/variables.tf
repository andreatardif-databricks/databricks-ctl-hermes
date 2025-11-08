variable "name" {
  description = "IAM role name"
  type        = string
}

variable "path" {
  description = "The path to the role. For more information about paths, see IAM Identifiers in the IAM User Guide. Example: /cicd/"
  type        = string
  default     = "/"
}

variable "assumable_role_arns" {
  description = "List of role ARNs that can assume this role"
  type        = list(string)
  default     = []
}

variable "policy_arns" {
  description = "Set of IAM policy ARNs to attach to the role"
  type        = set(string)
  default     = []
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

variable "instance_profile" {
  description = "Whether to create an IAM instance profile for this role (required for EC2 instances)"
  type        = bool
  default     = false
}
