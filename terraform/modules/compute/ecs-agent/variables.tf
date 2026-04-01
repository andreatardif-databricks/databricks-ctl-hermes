# terraform/modules/compute/ecs-agent/variables.tf

variable "cluster_name" {
  description = "Name for the ECS cluster and service"
  type        = string
}

variable "container_name" {
  description = "Name of the container in the task definition"
  type        = string
  default     = "agent"
}

variable "container_image" {
  description = "Docker image URI for the agent container"
  type        = string
}

variable "cpu" {
  description = "CPU units for the Fargate task (256 = 0.25 vCPU)"
  type        = number
  default     = 256
}

variable "memory" {
  description = "Memory in MiB for the Fargate task"
  type        = number
  default     = 512
}

variable "desired_count" {
  description = "Number of task instances to run"
  type        = number
  default     = 1
}

variable "environment_variables" {
  description = "Environment variables for the container"
  type = list(object({
    name  = string
    value = string
  }))
  default = []
}

variable "secrets" {
  description = "Secrets from Secrets Manager or SSM to inject as environment variables"
  type = list(object({
    name      = string
    valueFrom = string
  }))
  default = []
}

variable "secret_arns" {
  description = "List of Secrets Manager ARNs the execution role needs access to"
  type        = list(string)
  default     = []
}

variable "subnet_ids" {
  description = "Subnet IDs for the Fargate task networking"
  type        = list(string)
}

variable "security_group_ids" {
  description = "Security group IDs for the Fargate task"
  type        = list(string)
  default     = []
}

variable "assign_public_ip" {
  description = "Assign a public IP to the task (needed if in public subnet without NAT)"
  type        = bool
  default     = true
}

variable "docker_labels" {
  description = "Docker labels for the container (e.g. Datadog autodiscovery labels)"
  type        = map(string)
  default     = {}
}

variable "log_retention_days" {
  description = "CloudWatch log retention in days"
  type        = number
  default     = 30
}

variable "common_tags" {
  description = "Common tags to apply to all resources"
  type        = map(string)
  default     = {}
}
