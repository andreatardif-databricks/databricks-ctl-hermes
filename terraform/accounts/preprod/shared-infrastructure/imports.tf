# ==============================================================================
# ONE-TIME IMPORTS
# ==============================================================================
# Remove this file after the first successful apply.
#
# The execution log group was auto-created by API Gateway when execution
# logging was enabled. We're now managing it in Terraform to control retention
# and wire up Datadog forwarding.

import {
  to = module.convosim_api_gateway.aws_cloudwatch_log_group.execution_logs["dev"]
  id = "API-Gateway-Execution-Logs_${module.convosim_api_gateway.rest_api_id}/dev"
}
