variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "common_tags" {
  description = "Common tags for all resources"
  type        = map(string)
  default = {
    Project     = "hermes"
    ManagedBy   = "terraform"
    Environment = "prod"
  }
}
