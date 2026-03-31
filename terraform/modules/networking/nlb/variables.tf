# ==============================================================================
# VARIABLES - Network Load Balancer Module
# ==============================================================================

# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "project_name" {
  description = "Name of the project (used in resource naming)"
  type        = string
}

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
}

variable "name" {
  description = "Name identifier for the NLB (used in resource naming)"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where the NLB will be created"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for the NLB (must be in different AZs for HA)"
  type        = list(string)
}

variable "target_port" {
  description = "Port on the targets that the NLB forwards traffic to"
  type        = number
}

variable "targets" {
  description = "List of targets to register with the target group. Each target must have an `id` (IP address or instance ID)."
  type = list(object({
    id = string
  }))
}

# ==============================================================================
# OPTIONAL VARIABLES — TLS
# ==============================================================================

variable "enable_tls" {
  description = "Enable TLS (port 443) on the listener. When false, the listener uses TCP on `listener_port`."
  type        = bool
  default     = true
}

variable "certificate_arn" {
  description = "ARN of the ACM certificate for TLS. Required when enable_tls = true."
  type        = string
  default     = null
}

variable "listener_port" {
  description = "Port for the NLB listener. Defaults to 443 when enable_tls = true, 80 otherwise."
  type        = number
  default     = null
}

# ==============================================================================
# OPTIONAL VARIABLES — TARGET GROUP
# ==============================================================================

variable "target_type" {
  description = "Type of target for the target group: 'ip' or 'instance'"
  type        = string
  default     = "ip"

  validation {
    condition     = contains(["ip", "instance"], var.target_type)
    error_message = "target_type must be 'ip' or 'instance'."
  }
}

variable "health_check" {
  description = "Health check configuration for the target group"
  type = object({
    protocol            = optional(string, "TCP")
    port                = optional(number, null)
    path                = optional(string, null)
    interval            = optional(number, 30)
    timeout             = optional(number, 10)
    healthy_threshold   = optional(number, 3)
    unhealthy_threshold = optional(number, 3)
  })
  default = {}
}

variable "deregistration_delay" {
  description = "Amount of time (seconds) for the load balancer to wait before deregistering a target"
  type        = number
  default     = 300
}

# ==============================================================================
# OPTIONAL VARIABLES — SECURITY
# ==============================================================================

variable "allowed_cidr_blocks" {
  description = "CIDR blocks allowed to reach the NLB listener port"
  type        = list(string)
  default     = []
}

variable "allowed_security_group_ids" {
  description = "Security group IDs allowed to reach the NLB listener port"
  type        = list(string)
  default     = []
}

variable "target_security_group_id" {
  description = "Security group ID of the targets (used to scope NLB's outbound rule to targets only)"
  type        = string
  default     = null
}

# ==============================================================================
# OPTIONAL VARIABLES — LOAD BALANCER
# ==============================================================================

variable "internal" {
  description = "Whether the NLB is internal (true) or internet-facing (false)"
  type        = bool
  default     = true
}

variable "enable_cross_zone_load_balancing" {
  description = "Enable cross-zone load balancing"
  type        = bool
  default     = true
}

variable "enable_deletion_protection" {
  description = "Enable deletion protection for the NLB"
  type        = bool
  default     = false
}

# ==============================================================================
# OPTIONAL VARIABLES — TAGGING
# ==============================================================================

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}
