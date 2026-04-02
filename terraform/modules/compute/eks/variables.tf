# ==============================================================================
# REQUIRED VARIABLES
# ==============================================================================

variable "project_name" {
  description = "Name of the project (used for resource naming)"
  type        = string
}

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod, data-sandbox)"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID where EKS cluster will be created"
  type        = string
}

variable "subnet_ids" {
  description = "List of subnet IDs for EKS cluster (must be in at least 2 AZs)"
  type        = list(string)
  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "At least 2 subnets in different AZs are required for EKS."
  }
}

# ==============================================================================
# OPTIONAL VARIABLES - EKS Cluster Configuration
# ==============================================================================

variable "cluster_version" {
  description = "Kubernetes version for the EKS cluster"
  type        = string
  default     = "1.30"
}

variable "cluster_endpoint_public_access" {
  description = "Enable public API server endpoint"
  type        = bool
  default     = true
}

variable "cluster_endpoint_private_access" {
  description = "Enable private API server endpoint"
  type        = bool
  default     = true
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "List of CIDR blocks that can access the public API server endpoint"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "authentication_mode" {
  description = "EKS authentication mode. Set to API_AND_CONFIG_MAP to enable EKS Access Entries alongside the aws-auth ConfigMap. WARNING: this change is irreversible once applied."
  type        = string
  default     = null

  validation {
    condition     = var.authentication_mode == null || contains(["CONFIG_MAP", "API", "API_AND_CONFIG_MAP"], var.authentication_mode)
    error_message = "authentication_mode must be one of CONFIG_MAP, API, or API_AND_CONFIG_MAP."
  }
}

variable "access_entries" {
  description = <<-EOT
    Map of IAM principals to grant access to the EKS cluster via EKS Access Entries.
    Requires authentication_mode = "API" or "API_AND_CONFIG_MAP".

    Each entry supports:
      principal_arn : (required) IAM role or user ARN
      policy_arn    : (required) EKS access policy ARN
                      e.g. arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy
      type          : (optional) access scope type — "cluster" or "namespace" (default: "cluster")
      namespaces    : (optional) list of namespaces, only used when type = "namespace"
  EOT
  type = map(object({
    principal_arn = string
    policy_arn    = string
    type          = optional(string, "cluster")
    namespaces    = optional(list(string), [])
  }))
  default = {}
}

variable "enable_cluster_encryption" {
  description = "Enable envelope encryption of Kubernetes secrets"
  type        = bool
  default     = true
}

variable "cluster_enabled_log_types" {
  description = "List of control plane logging types to enable"
  type        = list(string)
  default     = ["api", "audit", "authenticator", "controllerManager", "scheduler"]
}

variable "cluster_log_retention_days" {
  description = "Number of days to retain cluster logs"
  type        = number
  default     = 30
}

# ==============================================================================
# OPTIONAL VARIABLES - Node Group Configuration
# ==============================================================================

variable "node_groups" {
  description = "Map of EKS managed node group configurations"
  type = map(object({
    desired_size   = number
    min_size       = number
    max_size       = number
    instance_types = list(string)
    capacity_type  = string # ON_DEMAND or SPOT
    disk_size      = number
    labels         = map(string)
    taints = list(object({
      key    = string
      value  = string
      effect = string
    }))
  }))
  default = {
    general = {
      desired_size   = 2
      min_size       = 1
      max_size       = 4
      instance_types = ["t3.medium"]
      capacity_type  = "ON_DEMAND"
      disk_size      = 50
      labels         = {}
      taints         = []
    }
  }
}

variable "node_group_ami_type" {
  description = "Type of Amazon Machine Image (AMI) for node groups"
  type        = string
  default     = "AL2_x86_64" # Amazon Linux 2
}

# ==============================================================================
# OPTIONAL VARIABLES - Networking & Security
# ==============================================================================

variable "allowed_security_group_ids" {
  description = "List of security group IDs allowed to communicate with the cluster"
  type        = list(string)
  default     = []
}

variable "additional_security_group_ids" {
  description = "Additional security group IDs to attach to the cluster"
  type        = list(string)
  default     = []
}

# ==============================================================================
# OPTIONAL VARIABLES - Add-ons
# ==============================================================================

variable "enable_aws_ebs_csi_driver" {
  description = "Enable AWS EBS CSI driver add-on for persistent volumes"
  type        = bool
  default     = true
}

variable "enable_vpc_cni" {
  description = "Enable AWS VPC CNI add-on for pod networking"
  type        = bool
  default     = true
}

variable "enable_coredns" {
  description = "Enable CoreDNS add-on for service discovery"
  type        = bool
  default     = true
}

variable "enable_kube_proxy" {
  description = "Enable kube-proxy add-on for network proxy"
  type        = bool
  default     = true
}

# ==============================================================================
# OPTIONAL VARIABLES - Tags
# ==============================================================================

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}
