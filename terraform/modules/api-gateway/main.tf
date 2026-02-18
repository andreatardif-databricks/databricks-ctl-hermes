# ==============================================================================
# REST API GATEWAY MODULE
# ==============================================================================
# REST API Gateway module for proxying requests to external HTTP endpoints
# Supports CORS configuration

# ==============================================================================
# REST API GATEWAY
# ==============================================================================

resource "aws_api_gateway_rest_api" "this" {
  name        = var.api_name
  description = var.api_description

  endpoint_configuration {
    types = ["REGIONAL"]
  }

  tags = merge(var.common_tags, {
    Name = var.api_name
  })
}

# ==============================================================================
# PROXY RESOURCE
# ==============================================================================
# Captures all paths under /{proxy+}

resource "aws_api_gateway_resource" "proxy" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_rest_api.this.root_resource_id
  path_part   = "{proxy+}"
}

# ==============================================================================
# METHODS
# ==============================================================================
# ANY method for proxy (/{proxy+}) path

resource "aws_api_gateway_method" "proxy_any" {
  rest_api_id   = aws_api_gateway_rest_api.this.id
  resource_id   = aws_api_gateway_resource.proxy.id
  http_method   = "ANY"
  authorization = "NONE"
}

# ==============================================================================
# INTEGRATIONS
# ==============================================================================
# AWS_PROXY integration invokes Lambda directly (no public internet hop)

resource "aws_api_gateway_integration" "proxy" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = aws_api_gateway_resource.proxy.id
  http_method = aws_api_gateway_method.proxy_any.http_method

  type                    = "AWS_PROXY"
  integration_http_method = "POST"
  uri                     = var.lambda_invoke_arn

  lifecycle {
    create_before_destroy = true
  }
}

# ==============================================================================
# LAMBDA PERMISSION
# ==============================================================================
# Allow API Gateway to invoke the Lambda function

resource "aws_lambda_permission" "api_gateway" {
  statement_id  = "AllowAPIGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = var.lambda_function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.this.execution_arn}/*/*"
}

# ==============================================================================
# GATEWAY RESPONSES (CORS on errors)
# ==============================================================================
# Handles CORS headers for API Gateway-level errors (before reaching Lambda)
# Covers 4xx/5xx errors like rate limiting, timeouts, WAF blocks, etc.

resource "aws_api_gateway_gateway_response" "response_4xx" {
  rest_api_id   = aws_api_gateway_rest_api.this.id
  response_type = "DEFAULT_4XX"

  response_parameters = {
    "gatewayresponse.header.Access-Control-Allow-Origin"      = "'*'"
    "gatewayresponse.header.Access-Control-Allow-Credentials" = "'true'"
  }
}

resource "aws_api_gateway_gateway_response" "response_5xx" {
  rest_api_id   = aws_api_gateway_rest_api.this.id
  response_type = "DEFAULT_5XX"

  response_parameters = {
    "gatewayresponse.header.Access-Control-Allow-Origin"      = "'*'"
    "gatewayresponse.header.Access-Control-Allow-Credentials" = "'true'"
  }
}

# ==============================================================================
# DEPLOYMENT
# ==============================================================================
# API Gateway deployments are immutable snapshots of the API configuration
# SHA1 triggers force new deployment when resources change (resource, method, integration)

resource "aws_api_gateway_deployment" "this" {
  rest_api_id = aws_api_gateway_rest_api.this.id

  triggers = {
    redeployment = sha1(jsonencode([
      aws_api_gateway_resource.proxy.id,
      aws_api_gateway_method.proxy_any.id,
      aws_api_gateway_integration.proxy.id,
      "v3-aws-proxy-integration",
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_api_gateway_method.proxy_any,
    aws_api_gateway_integration.proxy,
  ]
}

# ==============================================================================
# STAGES
# ==============================================================================
# Creates multiple stages (dev, staging, prod) with logging configuration

resource "aws_api_gateway_stage" "this" {
  for_each = var.stages

  deployment_id = aws_api_gateway_deployment.this.id
  rest_api_id   = aws_api_gateway_rest_api.this.id
  stage_name    = each.key

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_gateway[each.key].arn
    format = jsonencode({
      requestId      = "$context.requestId"
      caller         = "$context.identity.caller"
      user           = "$context.identity.user"
      requestTime    = "$context.requestTime"
      httpMethod     = "$context.httpMethod"
      resourcePath   = "$context.resourcePath"
      status         = "$context.status"
      protocol       = "$context.protocol"
      responseLength = "$context.responseLength"
    })
  }

  tags = merge(var.common_tags, {
    Name        = "${var.api_name}-${each.key}"
    Description = each.value.description
  })
}

# ==============================================================================
# METHOD SETTINGS (Execution Logging)
# ==============================================================================
# Configures CloudWatch execution logging and metrics per stage
# Configurable per stage via variables

resource "aws_api_gateway_method_settings" "all" {
  for_each = var.stages

  rest_api_id = aws_api_gateway_rest_api.this.id
  stage_name  = aws_api_gateway_stage.this[each.key].stage_name
  method_path = "*/*" # Apply to all methods

  settings {
    logging_level      = each.value.logging_level
    data_trace_enabled = each.value.data_trace_enabled
    metrics_enabled    = each.value.metrics_enabled
  }
}
