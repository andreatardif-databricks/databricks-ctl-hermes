# ==============================================================================
# API GATEWAY ACCOUNT SETTINGS
# ==============================================================================
# Account-level configuration for API Gateway CloudWatch logging.
# This is a singleton resource - only one per AWS account per region.
# All API Gateways in this account share this CloudWatch role.

# ==============================================================================
# IAM ROLE FOR API GATEWAY CLOUDWATCH LOGGING
# ==============================================================================

module "api_gateway_cloudwatch_role" {
  source = "../../../modules/iam/role"

  name = "api-gateway-cloudwatch-role"

  assume_role_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "apigateway.amazonaws.com"
        }
        Action = "sts:AssumeRole"
      }
    ]
  })

  policy_arns = {
    cloudwatch_logs = "arn:aws:iam::aws:policy/service-role/AmazonAPIGatewayPushToCloudWatchLogs"
  }

  tags = merge(var.common_tags, {
    Name = "api-gateway-cloudwatch-role"
  })
}

# ==============================================================================
# API GATEWAY ACCOUNT SETTINGS
# ==============================================================================
# Sets the CloudWatch role ARN at the API Gateway account level.
# This must be configured before any API Gateway can write execution logs.

resource "aws_api_gateway_account" "this" {
  cloudwatch_role_arn = module.api_gateway_cloudwatch_role.role_arn
}
