# Lambda API Router Module

This module creates an AWS Lambda function designed for API routing with the following features:

- **Lambda Function** with configurable runtime, timeout, and memory
- **IAM Execution Role** with permissions for SSM, Secrets Manager, and CloudWatch Logs
- **Function URL** (optional) for public HTTPS endpoint with CORS support
- **Lambda Layers** support for shared dependencies

## Usage

```hcl
module "api_router_lambda" {
  source = "../../../modules/lambda/api-router"

  # Required
  lambda_function_name = "api_router"
  lambda_handler       = "router.main"
  lambda_source_dir    = "${path.module}/../../../lambdas/endpoint-api"
  service_name         = "serving_endpoint"
  
  # Environment
  workspace      = "ctl-dev"
  workspace_name = "ctl-dev-us-east-1"
  environment    = "dev"
  customer       = "ctl"
  region         = "us-east-1"
  
  # Lambda config
  lambda_runtime = "python3.8"
  lambda_timeout = 800
  
  lambda_env_variables = {
    WORKSPACE = "ctl-dev-us-east-1"
  }
  
  # Function URL (public HTTPS endpoint)
  create_function_url = true
  
  # IAM permissions
  ssm_parameter_arns  = module.ssm_parameters.parameter_arns
  secret_manager_arns = module.secrets.secret_arns
  
  # Tags
  custom_tags = {
    service_group   = "texter_simulator"
    service_version = "v1"
  }
}
```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| `lambda_function_name` | Short name for the Lambda function | `string` | n/a | yes |
| `lambda_handler` | Entry point (file.function) | `string` | n/a | yes |
| `lambda_source_dir` | Path to Lambda source code | `string` | n/a | yes |
| `service_name` | Service name for naming | `string` | n/a | yes |
| `workspace` | Short workspace ID | `string` | n/a | yes |
| `workspace_name` | Full workspace name | `string` | n/a | yes |
| `environment` | Environment (dev/stg/prod) | `string` | n/a | yes |
| `customer` | Customer identifier | `string` | n/a | yes |
| `region` | AWS region | `string` | n/a | yes |
| `lambda_runtime` | Lambda runtime | `string` | `"python3.8"` | no |
| `lambda_timeout` | Timeout in seconds | `number` | `300` | no |
| `lambda_memory_size` | Memory in MB | `number` | `128` | no |
| `lambda_env_variables` | Environment variables | `map(string)` | `{}` | no |
| `create_function_url` | Create Function URL | `bool` | `false` | no |
| `ssm_parameter_arns` | SSM parameter ARNs | `list(string)` | `[]` | no |
| `secret_manager_arns` | Secret ARNs | `list(string)` | `[]` | no |

## Outputs

| Name | Description |
|------|-------------|
| `lambda_function_name` | Lambda function name |
| `lambda_arn` | Lambda function ARN |
| `lambda_invoke_arn` | ARN for invoking |
| `lambda_role_arn` | IAM role ARN |
| `lambda_function_url` | Function URL (if enabled) |

## Notes

- The Function URL has `authorization_type = "NONE"` - authentication is handled in the Lambda code via API keys stored in Secrets Manager
- SSM parameter permissions include wildcard access for `GetParametersByPath`
