# ==============================================================================
# CONVERSATION SIMULATOR API GATEWAY CONFIGURATION
# ==============================================================================

aws_region = "us-east-1"

# ==============================================================================
# API GATEWAY STAGES
# ==============================================================================
# Statically defined until Lambda is migrated from wakanda to hermes repo
# TODO: lift and shift lambda from wakanda to hermes -> https://crisistextline.atlassian.net/browse/DATA-1636
stages = {
  dev = {
    lambda_function_url = "https://4bskpdal7scjxzo7oksqat3c3i0bajdo.lambda-url.us-east-1.on.aws/"
    description         = "Development stage for Conversation Simulator API"
    # Execution logging - verbose for dev
    logging_level      = "INFO"
    data_trace_enabled = true
    metrics_enabled    = true
  }
}

# ==============================================================================
# COMMON TAGS
# ==============================================================================
common_tags = {
  Project     = "hermes"
  Environment = "preprod"
  ManagedBy   = "terraform"
  Component   = "convosim-api"
  Purpose     = "lambda-function-url-proxy"
}
