# ==============================================================================
# REST API GATEWAY MODULE
# ==============================================================================
# REST API Gateway module for proxying requests to external HTTP endpoints
# Supports CORS configuration

# ==============================================================================
# LOCALS
# ==============================================================================

locals {
  usage_plan_name = var.usage_plan_name != "" ? var.usage_plan_name : var.api_name
}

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
  rest_api_id      = aws_api_gateway_rest_api.this.id
  resource_id      = aws_api_gateway_resource.proxy.id
  http_method      = "ANY"
  authorization    = "NONE"
  api_key_required = length(var.api_keys) > 0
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
# CORS PREFLIGHT (OPTIONS)
# ==============================================================================
# MOCK integration handles OPTIONS preflight at the API Gateway level,
# avoiding Lambda invocation for every browser preflight request.

resource "aws_api_gateway_method" "proxy_options" {
  rest_api_id   = aws_api_gateway_rest_api.this.id
  resource_id   = aws_api_gateway_resource.proxy.id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "proxy_options" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = aws_api_gateway_resource.proxy.id
  http_method = aws_api_gateway_method.proxy_options.http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = jsonencode({ statusCode = 200 })
  }
}

resource "aws_api_gateway_method_response" "proxy_options" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = aws_api_gateway_resource.proxy.id
  http_method = aws_api_gateway_method.proxy_options.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Origin"  = true
    "method.response.header.Access-Control-Allow-Methods" = true
    "method.response.header.Access-Control-Allow-Headers" = true
  }

  response_models = {
    "application/json" = "Empty"
  }
}

resource "aws_api_gateway_integration_response" "proxy_options" {
  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = aws_api_gateway_resource.proxy.id
  http_method = aws_api_gateway_method.proxy_options.http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
    "method.response.header.Access-Control-Allow-Methods" = "'POST, GET, OPTIONS'"
    "method.response.header.Access-Control-Allow-Headers" = "'*'"
  }

  depends_on = [aws_api_gateway_integration.proxy_options]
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
    "gatewayresponse.header.Access-Control-Allow-Origin" = "'*'"
  }

  response_templates = {
    "application/json" = "{\"message\":$context.error.messageString}"
  }
}

resource "aws_api_gateway_gateway_response" "response_5xx" {
  rest_api_id   = aws_api_gateway_rest_api.this.id
  response_type = "DEFAULT_5XX"

  response_parameters = {
    "gatewayresponse.header.Access-Control-Allow-Origin" = "'*'"
  }

  response_templates = {
    "application/json" = "{\"message\":$context.error.messageString}"
  }
}

# ==============================================================================
# API KEYS AND USAGE PLAN
# ==============================================================================
# Creates one API key per entry in var.api_keys and associates all keys
# with a shared usage plan. The usage plan is linked to every stage.
# Only created when var.api_keys is non-empty.

resource "aws_api_gateway_api_key" "this" {
  for_each = { for k in var.api_keys : k.name => k }

  name        = each.key
  description = each.value.description
  enabled     = true

  tags = merge(var.common_tags, {
    Name = each.key
  })
}

resource "aws_api_gateway_usage_plan" "this" {
  count = length(var.api_keys) > 0 ? 1 : 0

  name        = local.usage_plan_name
  description = "Usage plan for ${local.usage_plan_name}"

  dynamic "api_stages" {
    for_each = aws_api_gateway_stage.this
    content {
      api_id = aws_api_gateway_rest_api.this.id
      stage  = api_stages.value.stage_name
    }
  }

  dynamic "throttle_settings" {
    for_each = var.usage_plan_throttle != null ? [var.usage_plan_throttle] : []
    content {
      rate_limit  = throttle_settings.value.rate_limit
      burst_limit = throttle_settings.value.burst_limit
    }
  }

  dynamic "quota_settings" {
    for_each = var.usage_plan_quota != null ? [var.usage_plan_quota] : []
    content {
      limit  = quota_settings.value.limit
      period = quota_settings.value.period
    }
  }
}

resource "aws_api_gateway_usage_plan_key" "this" {
  for_each = { for k in var.api_keys : k.name => k }

  key_id        = aws_api_gateway_api_key.this[each.key].id
  key_type      = "API_KEY"
  usage_plan_id = aws_api_gateway_usage_plan.this[0].id
}

# ==============================================================================
# SECRETS MANAGER (opt-in: persist API key values)
# ==============================================================================
# When api_key_secret_name_prefix is set, stores each API key value in
# Secrets Manager so downstream consumers (CI, other services) can retrieve
# keys without Terraform output access.

resource "aws_secretsmanager_secret" "api_key" {
  for_each = var.api_key_secret_name_prefix != "" ? {
    for k in var.api_keys : k.name => k
  } : {}

  name        = "${var.api_key_secret_name_prefix}/${each.key}"
  description = "API Gateway API key for ${each.key}"

  tags = merge(var.common_tags, {
    Name = each.key
  })
}

resource "aws_secretsmanager_secret_version" "api_key" {
  for_each = aws_secretsmanager_secret.api_key

  secret_id     = each.value.id
  secret_string = aws_api_gateway_api_key.this[each.key].value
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
      aws_api_gateway_method.proxy_options.id,
      aws_api_gateway_integration.proxy_options.id,
      aws_api_gateway_integration_response.proxy_options.id,
      "v6-api-key-required",
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }

  depends_on = [
    aws_api_gateway_method.proxy_any,
    aws_api_gateway_integration.proxy,
    aws_api_gateway_method.proxy_options,
    aws_api_gateway_integration.proxy_options,
    aws_api_gateway_integration_response.proxy_options,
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
