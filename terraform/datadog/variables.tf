# ==============================================================================
# DATADOG CREDENTIALS
# ==============================================================================
# Set via TF_VAR_datadog_api_key and TF_VAR_datadog_app_key in Spacelift context

variable "datadog_api_key" {
  description = "Datadog API key for authentication"
  type        = string
  sensitive   = true
}

variable "datadog_app_key" {
  description = "Datadog Application key for authentication"
  type        = string
  sensitive   = true
}

