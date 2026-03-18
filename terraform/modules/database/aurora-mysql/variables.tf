# ==============================================================================
# AURORA MYSQL MODULE - VARIABLES
# ==============================================================================

# ------------------------------------------------------------------------------
# REQUIRED
# ------------------------------------------------------------------------------

variable "name_prefix" {
  description = "Name prefix for all resources (e.g., hermes-platformdb-test)"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for the security group"
  type        = string
}

variable "subnet_ids" {
  description = "Subnet IDs for the DB subnet group"
  type        = list(string)
}

# ------------------------------------------------------------------------------
# ENGINE
# ------------------------------------------------------------------------------

variable "engine_version" {
  description = "Aurora MySQL engine version (e.g., 8.0.mysql_aurora.3.08.2)"
  type        = string
  default     = "8.0.mysql_aurora.3.08.2"
}

variable "parameter_group_family" {
  description = "Aurora parameter group family (e.g., aurora-mysql8.0)"
  type        = string
  default     = "aurora-mysql8.0"
}

# ------------------------------------------------------------------------------
# CLUSTER
# ------------------------------------------------------------------------------

variable "snapshot_identifier" {
  description = "DB cluster snapshot identifier to restore from. Leave null to create an empty cluster."
  type        = string
  default     = null
}

variable "database_name" {
  description = "Name of the default database to create. Ignored when restoring from snapshot."
  type        = string
  default     = null
}

variable "master_username" {
  description = "Master username. Ignored when restoring from snapshot."
  type        = string
  default     = "admin"
}

variable "master_password" {
  description = "Master password. Ignored when restoring from snapshot. Set via aws rds modify-db-cluster after restore."
  type        = string
  default     = null
  sensitive   = true
}

variable "storage_encrypted" {
  description = "Whether the cluster storage is encrypted"
  type        = bool
  default     = true
}

variable "kms_key_arn" {
  description = "ARN of the KMS key for cluster encryption. If null, uses the default aws/rds key."
  type        = string
  default     = null
}

variable "deletion_protection" {
  description = "Enable deletion protection on the cluster"
  type        = bool
  default     = false
}

variable "skip_final_snapshot" {
  description = "Skip final snapshot when deleting the cluster"
  type        = bool
  default     = true
}

variable "final_snapshot_identifier" {
  description = "Name of the final snapshot when the cluster is deleted. Required if skip_final_snapshot is false."
  type        = string
  default     = null
}

variable "backup_retention_period" {
  description = "Number of days to retain backups"
  type        = number
  default     = 1
}

variable "preferred_backup_window" {
  description = "Daily time range for automated backups (UTC)"
  type        = string
  default     = "04:00-05:00"
}

variable "preferred_maintenance_window" {
  description = "Weekly time range for maintenance (UTC)"
  type        = string
  default     = "sun:06:00-sun:07:00"
}

variable "apply_immediately" {
  description = "Apply changes immediately instead of during the next maintenance window"
  type        = bool
  default     = true
}

# ------------------------------------------------------------------------------
# INSTANCES
# ------------------------------------------------------------------------------

variable "instance_count" {
  description = "Number of cluster instances (1 = writer only, 2+ = writer + readers)"
  type        = number
  default     = 1

  validation {
    condition     = var.instance_count >= 1
    error_message = "Must have at least 1 instance."
  }
}

variable "instance_class" {
  description = "Instance class for Aurora MySQL instances. Use 'db.serverless' for serverless v2."
  type        = string
  default     = "db.t4g.medium"
}

variable "serverlessv2_scaling" {
  description = "Serverless v2 scaling configuration. Required when instance_class is 'db.serverless'."
  type = object({
    min_capacity = number
    max_capacity = number
  })
  default = null
}

variable "enable_http_endpoint" {
  description = "Enable the Data API (HTTP endpoint) for the cluster. Requires serverless v2."
  type        = bool
  default     = false
}

variable "iam_database_authentication_enabled" {
  description = "Enable IAM database authentication. Required for CDC users with AWSAuthenticationPlugin."
  type        = bool
  default     = false
}

variable "publicly_accessible" {
  description = "Whether instances are publicly accessible"
  type        = bool
  default     = false
}

variable "performance_insights_enabled" {
  description = "Enable Performance Insights"
  type        = bool
  default     = false
}

variable "auto_minor_version_upgrade" {
  description = "Enable automatic minor version upgrades"
  type        = bool
  default     = true
}

# ------------------------------------------------------------------------------
# PARAMETER GROUP
# ------------------------------------------------------------------------------

variable "parameter_group_suffix" {
  description = "Suffix for the parameter group name (appended to name_prefix)"
  type        = string
  default     = "params"
}

variable "parameter_group_description" {
  description = "Description for the cluster parameter group"
  type        = string
  default     = "Aurora MySQL cluster parameter group"
}

variable "cluster_parameters" {
  description = "List of cluster parameters to set"
  type = list(object({
    name         = string
    value        = string
    apply_method = optional(string, "pending-reboot")
  }))
  default = []
}

# ------------------------------------------------------------------------------
# SECURITY GROUP
# ------------------------------------------------------------------------------

variable "security_group_description" {
  description = "Description for the MySQL security group"
  type        = string
  default     = "Security group for Aurora MySQL"
}

variable "ingress_rules" {
  description = "List of ingress rules for the MySQL security group"
  type = list(object({
    description     = string
    from_port       = optional(number, 3306)
    to_port         = optional(number, 3306)
    protocol        = optional(string, "tcp")
    cidr_blocks     = optional(list(string), [])
    security_groups = optional(list(string), [])
  }))
  default = []
}

# ------------------------------------------------------------------------------
# TAGS
# ------------------------------------------------------------------------------

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default     = {}
}
