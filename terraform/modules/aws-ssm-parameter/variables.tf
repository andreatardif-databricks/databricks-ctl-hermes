# ==============================================================================
# AWS SSM PARAMETER MODULE - VARIABLES
# ==============================================================================

variable "parameter_name" {
  description = "Name of the SSM parameter. Must begin with a forward slash (/)"
  type        = string

  validation {
    condition     = can(regex("^/", var.parameter_name))
    error_message = "Parameter name must begin with a forward slash (/)."
  }
}

variable "parameter_description" {
  description = "Description of the SSM parameter"
  type        = string
  default     = ""
}

variable "parameter_type" {
  description = "Type of the SSM parameter. Valid values: String, StringList, SecureString"
  type        = string
  default     = "String"

  validation {
    condition     = contains(["String", "StringList", "SecureString"], var.parameter_type)
    error_message = "Parameter type must be one of: String, StringList, SecureString."
  }
}

variable "parameter_value" {
  description = "Value of the SSM parameter"
  type        = string
}

variable "parameter_tier" {
  description = "Tier of the SSM parameter. Valid values: Standard, Advanced, Intelligent-Tiering"
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard", "Advanced", "Intelligent-Tiering"], var.parameter_tier)
    error_message = "Parameter tier must be one of: Standard, Advanced, Intelligent-Tiering."
  }
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "parameter_tags" {
  description = "Additional tags specific to this parameter"
  type        = map(string)
  default     = {}
}
