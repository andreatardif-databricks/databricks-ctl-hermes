# Lambda Cross-Account Database Access Deployment Guide

This guide explains how to deploy a Lambda function in the data-sandbox account that can access PostgreSQL data in the preprod account.

## Architecture

```
Lambda (data-sandbox) → Cross-Account Role (preprod) → PostgreSQL RDS
Account: 851725615284 → Account: 533267194638 → Chimera Database
```

## Prerequisites

1. **Cross-account IAM role** already deployed (from previous work)
2. **PostgreSQL client library** (psycopg2) Lambda layer
3. **VPC configuration** (optional, if Lambda needs VPC access)

## Step 1: Create psycopg2 Lambda Layer

Lambda needs the psycopg2 library to connect to PostgreSQL. Create a Lambda layer:

### Option A: Use Pre-built Layer
```bash
# Use the Klayers psycopg2 layer
# ARN: arn:aws:lambda:us-east-1:898466741470:layer:psycopg2-py39:2
```

### Option B: Build Your Own Layer
```bash
# Create layer directory
mkdir -p lambda-layers/psycopg2/python

# Install psycopg2 in layer directory
cd lambda-layers/psycopg2
pip install psycopg2-binary -t python/

# Create layer zip
zip -r psycopg2-layer.zip python/

# Upload to AWS
aws lambda publish-layer-version \
    --layer-name hermes-psycopg2-layer \
    --zip-file fileb://psycopg2-layer.zip \
    --compatible-runtimes python3.9 \
    --description "PostgreSQL adapter for Python"
```

## Step 2: Prepare Lambda Code

```bash
# Create lambda code directory
mkdir -p terraform/accounts/modules/lambda/lambda_code

# Copy the Python code
cp lambda/lambda_chimera_db.py terraform/accounts/modules/lambda/lambda_code/
```

## Step 3: Update Main Terraform Configuration

Add the Lambda module to your main configuration:

```hcl
# terraform/accounts/data-sandbox/main.tf

module "chimera_lambda" {
  source = "../modules/lambda"
  
  chimera_external_id = var.chimera_external_id
  chimera_db_endpoint = var.chimera_db_endpoint
  chimera_db_user     = var.chimera_db_user
  
  common_tags = var.common_tags
}
```

## Step 4: Deploy

```bash
cd terraform/accounts/data-sandbox

# Initialize and apply
tofu init
tofu plan
tofu apply
```

## Step 5: Test the Lambda Function

### Test Count Query
```bash
aws lambda invoke \
    --function-name hermes-chimera-db-access \
    --payload '{"query_type":"count"}' \
    response.json

cat response.json
```

### Test Regional Summary
```bash
aws lambda invoke \
    --function-name hermes-chimera-db-access \
    --payload '{"query_type":"regional_summary"}' \
    response.json

cat response.json
```

### Test Recent Affiliates
```bash
aws lambda invoke \
    --function-name hermes-chimera-db-access \
    --payload '{"query_type":"recent_affiliates"}' \
    response.json

cat response.json
```

## Example Responses

### Count Query Response
```json
{
  "statusCode": 200,
  "body": {
    "success": true,
    "data": {
      "query_type": "count",
      "region_filter": null,
      "total_affiliates": 1250
    },
    "timestamp": "2025-09-22T20:15:30.123456"
  }
}
```

### Regional Summary Response
```json
{
  "statusCode": 200,
  "body": {
    "success": true,
    "data": {
      "query_type": "regional_summary",
      "regions": [
        {
          "region_id": "US-WEST",
          "affiliate_count": 450,
          "first_created": "2024-01-15T10:30:00",
          "last_created": "2025-09-20T14:22:00"
        },
        {
          "region_id": "US-EAST", 
          "affiliate_count": 380,
          "first_created": "2024-02-01T09:15:00",
          "last_created": "2025-09-21T16:45:00"
        }
      ]
    },
    "timestamp": "2025-09-22T20:16:15.789012"
  }
}
```

## Environment Variables

The Lambda function uses these environment variables (automatically set by Terraform):

- `CHIMERA_CROSS_ACCOUNT_ROLE_ARN`: Cross-account role to assume
- `CHIMERA_EXTERNAL_ID`: External ID for role assumption
- `CHIMERA_DB_ENDPOINT`: Database endpoint
- `CHIMERA_DB_PORT`: Database port (5432)
- `CHIMERA_DB_NAME`: Database name (chimera)
- `CHIMERA_DB_USER`: Database user (chimera_data_eng_ro)

## Security Features

1. **External ID validation**: Prevents confused deputy attacks
2. **IAM authentication**: No database passwords stored
3. **Least privilege**: Lambda can only assume the specific cross-account role
4. **Temporary credentials**: Database tokens expire after 15 minutes
5. **CloudWatch logging**: All access is logged

## Error Handling

The Lambda function handles these error scenarios:

1. **Role assumption failure**: Returns 500 with error details
2. **Database connection failure**: Returns 500 with error details  
3. **Invalid query type**: Returns 500 with validation error
4. **Database query failure**: Returns 500 with SQL error details

## Monitoring

Monitor the Lambda function through:

1. **CloudWatch Logs**: `/aws/lambda/hermes-chimera-db-access`
2. **CloudWatch Metrics**: Lambda duration, errors, invocations
3. **X-Ray Tracing**: (optional) Add tracing for detailed performance analysis

## Integration Examples

### API Gateway Integration
```python
# Add API Gateway trigger to Lambda for HTTP access
# Returns JSON responses suitable for web applications
```

### EventBridge Integration  
```python
# Trigger Lambda on schedule for automated reporting
# Process affiliate data changes in real-time
```

### Step Functions Integration
```python
# Chain multiple database operations
# Build complex data processing workflows
```

## Troubleshooting

### Common Issues

1. **"Unable to import module"**: Check psycopg2 layer attachment
2. **"Role assumption failed"**: Verify external ID and cross-account trust policy
3. **"Database connection timeout"**: Check VPC/security group configuration
4. **"Authentication failed"**: Verify IAM database authentication is enabled

### Debug Commands

```bash
# Check Lambda logs
aws logs tail /aws/lambda/hermes-chimera-db-access --follow

# Test role assumption manually
aws sts assume-role \
    --role-arn "arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro" \
    --role-session-name "debug-test" \
    --external-id "hermes-sandbox-chimera-access"
```

## Next Steps

1. **Add more query types**: Extend the Lambda to support additional affiliate analytics
2. **Add caching**: Use ElastiCache to cache frequently requested data
3. **Add batch processing**: Support bulk data operations
4. **Add streaming**: Use Kinesis for real-time data processing
5. **Add API Gateway**: Expose Lambda via REST API for web applications
