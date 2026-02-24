# ==============================================================================
# REST API GATEWAY MODULE
# ==============================================================================
# REST API Gateway module for proxying requests to external HTTP endpoints
# Supports CORS configuration
# Supports explicit route definitions (replaces {proxy+} catch-all when set)

# ==============================================================================
# LOCALS
# ==============================================================================

locals {
  usage_plan_name     = var.usage_plan_name != "" ? var.usage_plan_name : var.api_name
  use_explicit_routes = length(var.routes) > 0

  # ---------------------------------------------------------------------------
  # Path segment tree — builds aws_api_gateway_resource entries from flat routes
  # ---------------------------------------------------------------------------
  # Given routes like ["api/v1/summary/invocation", "api/v2/texter_simulator"],
  # we need resources for every intermediate segment:
  #   Level 1: "api"
  #   Level 2: "api/v1", "api/v2"
  #   Level 3: "api/v1/summary", "api/v2/texter_simulator", ...
  #   Level 4: "api/v1/summary/invocation"
  #
  # Each level is a separate resource block to avoid Terraform self-reference
  # cycles (a single for_each resource cannot reference its own instances).

  # Collect every prefix of every route path
  _prefix_lists = [
    for r in var.routes : [
      for i in range(length(split("/", r.path))) :
      join("/", slice(split("/", r.path), 0, i + 1))
    ]
  ]
  all_prefixes = toset(flatten(local._prefix_lists))

  # Split prefixes by depth level (number of segments)
  # Level 1: single segment (e.g., "api")
  # Level 2: two segments (e.g., "api/v1")
  # Level 3: three segments (e.g., "api/v1/summary")
  # Level 4: four segments (e.g., "api/v1/summary/invocation")
  segments_l1 = {
    for p in local.all_prefixes : p => {
      path_part = p
    } if length(split("/", p)) == 1
  }
  segments_l2 = {
    for p in local.all_prefixes : p => {
      parent_key = join("/", slice(split("/", p), 0, 1))
      path_part  = element(split("/", p), 1)
    } if length(split("/", p)) == 2
  }
  segments_l3 = {
    for p in local.all_prefixes : p => {
      parent_key = join("/", slice(split("/", p), 0, 2))
      path_part  = element(split("/", p), 2)
    } if length(split("/", p)) == 3
  }
  segments_l4 = {
    for p in local.all_prefixes : p => {
      parent_key = join("/", slice(split("/", p), 0, 3))
      path_part  = element(split("/", p), 3)
    } if length(split("/", p)) == 4
  }

  # Unified lookup: full path → resource ID (populated after resource creation)
  # Used by methods, integrations, and CORS resources to find the correct
  # API Gateway resource regardless of depth level.
  route_resource_ids = merge(
    { for k, v in aws_api_gateway_resource.route_l1 : k => v.id },
    { for k, v in aws_api_gateway_resource.route_l2 : k => v.id },
    { for k, v in aws_api_gateway_resource.route_l3 : k => v.id },
    { for k, v in aws_api_gateway_resource.route_l4 : k => v.id },
  )

  # Map keyed by "path::method" for method/integration creation
  route_methods = {
    for r in var.routes : "${r.path}::${r.method}" => {
      path   = r.path
      method = r.method
    }
  }

  # Set of leaf paths (actual route endpoints) for CORS OPTIONS
  route_leaf_paths = toset([for r in var.routes : r.path])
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
# PROXY RESOURCE (legacy catch-all — disabled when explicit routes are set)
# ==============================================================================
# Captures all paths under /{proxy+}

resource "aws_api_gateway_resource" "proxy" {
  count = local.use_explicit_routes ? 0 : 1

  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_rest_api.this.root_resource_id
  path_part   = "{proxy+}"
}

# ==============================================================================
# PROXY METHODS (legacy)
# ==============================================================================
# ANY method for proxy (/{proxy+}) path

resource "aws_api_gateway_method" "proxy_any" {
  count = local.use_explicit_routes ? 0 : 1

  rest_api_id      = aws_api_gateway_rest_api.this.id
  resource_id      = aws_api_gateway_resource.proxy[0].id
  http_method      = "ANY"
  authorization    = "NONE"
  api_key_required = length(var.api_keys) > 0
}

# ==============================================================================
# PROXY INTEGRATIONS (legacy)
# ==============================================================================
# AWS_PROXY integration invokes Lambda directly (no public internet hop)

resource "aws_api_gateway_integration" "proxy" {
  count = local.use_explicit_routes ? 0 : 1

  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = aws_api_gateway_resource.proxy[0].id
  http_method = aws_api_gateway_method.proxy_any[0].http_method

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
# PROXY CORS PREFLIGHT (OPTIONS) — legacy
# ==============================================================================
# MOCK integration handles OPTIONS preflight at the API Gateway level,
# avoiding Lambda invocation for every browser preflight request.

resource "aws_api_gateway_method" "proxy_options" {
  count = local.use_explicit_routes ? 0 : 1

  rest_api_id   = aws_api_gateway_rest_api.this.id
  resource_id   = aws_api_gateway_resource.proxy[0].id
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "proxy_options" {
  count = local.use_explicit_routes ? 0 : 1

  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = aws_api_gateway_resource.proxy[0].id
  http_method = aws_api_gateway_method.proxy_options[0].http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = jsonencode({ statusCode = 200 })
  }
}

resource "aws_api_gateway_method_response" "proxy_options" {
  count = local.use_explicit_routes ? 0 : 1

  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = aws_api_gateway_resource.proxy[0].id
  http_method = aws_api_gateway_method.proxy_options[0].http_method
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
  count = local.use_explicit_routes ? 0 : 1

  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = aws_api_gateway_resource.proxy[0].id
  http_method = aws_api_gateway_method.proxy_options[0].http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
    "method.response.header.Access-Control-Allow-Methods" = "'POST, GET, OPTIONS'"
    "method.response.header.Access-Control-Allow-Headers" = "'*'"
  }

  depends_on = [aws_api_gateway_integration.proxy_options]
}

# ==============================================================================
# EXPLICIT ROUTE RESOURCES (split by depth to avoid Terraform cycle)
# ==============================================================================
# One resource per unique path segment in the route tree.
# Split into 4 levels so each level only references the previous one.
# Only created when var.routes is non-empty.

resource "aws_api_gateway_resource" "route_l1" {
  for_each = local.use_explicit_routes ? local.segments_l1 : {}

  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_rest_api.this.root_resource_id
  path_part   = each.value.path_part
}

resource "aws_api_gateway_resource" "route_l2" {
  for_each = local.use_explicit_routes ? local.segments_l2 : {}

  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.route_l1[each.value.parent_key].id
  path_part   = each.value.path_part
}

resource "aws_api_gateway_resource" "route_l3" {
  for_each = local.use_explicit_routes ? local.segments_l3 : {}

  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.route_l2[each.value.parent_key].id
  path_part   = each.value.path_part
}

resource "aws_api_gateway_resource" "route_l4" {
  for_each = local.use_explicit_routes ? local.segments_l4 : {}

  rest_api_id = aws_api_gateway_rest_api.this.id
  parent_id   = aws_api_gateway_resource.route_l3[each.value.parent_key].id
  path_part   = each.value.path_part
}

# ==============================================================================
# EXPLICIT ROUTE METHODS
# ==============================================================================
# One method per route (e.g., POST on each leaf path)

resource "aws_api_gateway_method" "route" {
  for_each = local.use_explicit_routes ? local.route_methods : {}

  rest_api_id      = aws_api_gateway_rest_api.this.id
  resource_id      = local.route_resource_ids[each.value.path]
  http_method      = each.value.method
  authorization    = "NONE"
  api_key_required = length(var.api_keys) > 0
}

# ==============================================================================
# EXPLICIT ROUTE INTEGRATIONS
# ==============================================================================
# AWS_PROXY integration to the same Lambda for each route

resource "aws_api_gateway_integration" "route" {
  for_each = local.use_explicit_routes ? local.route_methods : {}

  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = local.route_resource_ids[each.value.path]
  http_method = aws_api_gateway_method.route[each.key].http_method

  type                    = "AWS_PROXY"
  integration_http_method = "POST"
  uri                     = var.lambda_invoke_arn
}

# ==============================================================================
# EXPLICIT ROUTE CORS PREFLIGHT (OPTIONS)
# ==============================================================================
# MOCK integration for OPTIONS on each leaf route path

resource "aws_api_gateway_method" "route_options" {
  for_each = local.use_explicit_routes ? local.route_leaf_paths : toset([])

  rest_api_id   = aws_api_gateway_rest_api.this.id
  resource_id   = local.route_resource_ids[each.value]
  http_method   = "OPTIONS"
  authorization = "NONE"
}

resource "aws_api_gateway_integration" "route_options" {
  for_each = local.use_explicit_routes ? local.route_leaf_paths : toset([])

  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = local.route_resource_ids[each.value]
  http_method = aws_api_gateway_method.route_options[each.value].http_method
  type        = "MOCK"

  request_templates = {
    "application/json" = jsonencode({ statusCode = 200 })
  }
}

resource "aws_api_gateway_method_response" "route_options" {
  for_each = local.use_explicit_routes ? local.route_leaf_paths : toset([])

  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = local.route_resource_ids[each.value]
  http_method = aws_api_gateway_method.route_options[each.value].http_method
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

resource "aws_api_gateway_integration_response" "route_options" {
  for_each = local.use_explicit_routes ? local.route_leaf_paths : toset([])

  rest_api_id = aws_api_gateway_rest_api.this.id
  resource_id = local.route_resource_ids[each.value]
  http_method = aws_api_gateway_method.route_options[each.value].http_method
  status_code = "200"

  response_parameters = {
    "method.response.header.Access-Control-Allow-Origin"  = "'*'"
    "method.response.header.Access-Control-Allow-Methods" = "'POST, GET, OPTIONS'"
    "method.response.header.Access-Control-Allow-Headers" = "'*'"
  }

  depends_on = [aws_api_gateway_integration.route_options]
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
    redeployment = sha1(jsonencode(concat(
      # Proxy resources (empty list when explicit routes are used)
      [for r in aws_api_gateway_resource.proxy : r.id],
      [for m in aws_api_gateway_method.proxy_any : m.id],
      [for i in aws_api_gateway_integration.proxy : i.id],
      [for m in aws_api_gateway_method.proxy_options : m.id],
      [for i in aws_api_gateway_integration.proxy_options : i.id],
      [for ir in aws_api_gateway_integration_response.proxy_options : ir.id],
      # Explicit route resources (empty map when proxy is used)
      [for r in aws_api_gateway_resource.route_l1 : r.id],
      [for r in aws_api_gateway_resource.route_l2 : r.id],
      [for r in aws_api_gateway_resource.route_l3 : r.id],
      [for r in aws_api_gateway_resource.route_l4 : r.id],
      [for m in aws_api_gateway_method.route : m.id],
      [for i in aws_api_gateway_integration.route : i.id],
      [for m in aws_api_gateway_method.route_options : m.id],
      [for i in aws_api_gateway_integration.route_options : i.id],
      [for ir in aws_api_gateway_integration_response.route_options : ir.id],
      ["v8-fix-stale-snapshot"],
    )))
  }

  depends_on = [
    # Proxy resources
    aws_api_gateway_method.proxy_any,
    aws_api_gateway_integration.proxy,
    aws_api_gateway_method.proxy_options,
    aws_api_gateway_integration.proxy_options,
    aws_api_gateway_integration_response.proxy_options,
    # Explicit route resources
    aws_api_gateway_resource.route_l1,
    aws_api_gateway_resource.route_l2,
    aws_api_gateway_resource.route_l3,
    aws_api_gateway_resource.route_l4,
    aws_api_gateway_method.route,
    aws_api_gateway_integration.route,
    aws_api_gateway_method.route_options,
    aws_api_gateway_integration.route_options,
    aws_api_gateway_integration_response.route_options,
  ]

  lifecycle {
    create_before_destroy = true
  }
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
