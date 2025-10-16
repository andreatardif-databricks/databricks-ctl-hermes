# Chimera Lambda CDC Reader - Testing Guide

**Branch:** `chimera-lambda-cdc-access`
**Date:** October 15, 2025

## Current Status

✅ Terraform applied - Lambda has new IAM permissions and environment variables
⏳ Docker build in progress - Building new image with database connection code
⏸️ Lambda currently running old "Hello World" code

## Step-by-Step Testing Instructions

### Step 1: Verify Docker Build Completed

```bash
cd /Users/apasha/git/hermes/lambdas/chimera-cdc-reader

# Check if the build completed
docker images | grep chimera-cdc-reader
```

**Expected:** You should see a new image created recently.

### Step 2: Tag and Push Docker Image to ECR

```bash
# Authenticate to ECR (if needed)
aws ecr get-login-password --region us-east-1 --profile data-sandbox-sso-administrator-access | \
  docker login --username AWS --password-stdin 851725615284.dkr.ecr.us-east-1.amazonaws.com

# Tag the image
docker tag chimera-cdc-reader:latest \
  851725615284.dkr.ecr.us-east-1.amazonaws.com/hermes-data-sandbox-chimera-cdc-reader:latest

# Push to ECR
docker push 851725615284.dkr.ecr.us-east-1.amazonaws.com/hermes-data-sandbox-chimera-cdc-reader:latest
```

**Expected output:** `latest: digest: sha256:...` indicating successful push.

### Step 3: Update Lambda Function

```bash
# Force Lambda to use the new image
aws lambda update-function-code \
  --function-name hermes-data-sandbox-chimera-cdc-reader \
  --profile data-sandbox-sso-administrator-access \
  --region us-east-1 \
  --image-uri 851725615284.dkr.ecr.us-east-1.amazonaws.com/hermes-data-sandbox-chimera-cdc-reader:latest

# Wait for update to complete (30-60 seconds)
sleep 45
```

**Expected output:** JSON with `"LastUpdateStatus": "InProgress"` or `"Successful"`.

### Step 4: Test the Lambda Function

```bash
# Test with default parameters (5 records from both tables)
aws lambda invoke \
  --function-name hermes-data-sandbox-chimera-cdc-reader \
  --profile data-sandbox-sso-administrator-access \
  --region us-east-1 \
  --cli-binary-format raw-in-base64-out \
  --payload '{"limit": 5}' \
  /tmp/lambda-response.json

# View the response
cat /tmp/lambda-response.json | jq .
```

**Expected output (SUCCESS):**
```json
{
  "statusCode": 200,
  "body": {
    "statusCode": 200,
    "request_id": "...",
    "function": "hermes-data-sandbox-chimera-cdc-reader",
    "data": {
      "example_messages": {
        "count": 5,
        "records": [...]
      },
      "follow_up_prompts": {
        "count": 5,
        "records": [...]
      }
    }
  }
}
```

**Expected output (FAILURE - OLD CODE):**
```json
{
  "statusCode": 200,
  "body": {
    "message": "Hello World from Chimera CDC Reader!",
    ...
  }
}
```
→ If you see this, the Lambda didn't update. Wait longer and check Lambda status.

### Step 5: Check CloudWatch Logs

```bash
# View detailed logs
aws logs tail /aws/lambda/hermes-data-sandbox-chimera-cdc-reader \
  --profile data-sandbox-sso-administrator-access \
  --region us-east-1 \
  --since 5m \
  --follow
```

**Look for these log messages (SUCCESS):**
```
Chimera CDC Reader Lambda invoked
Assuming cross-account role: arn:aws:iam::533267194638:role/...
Successfully assumed cross-account role
Generating database auth token...
Successfully generated database auth token
Connecting to database: shared-chimera-dev-backend.cluster-ro-...
Successfully connected to database
Fetching example messages...
Retrieved X example messages
Fetching follow-up prompts...
Retrieved X follow-up prompts
Successfully completed queries
```

**Look for these errors (if any):**
- `Failed to assume cross-account role` → IAM permissions issue
- `Database connection failed` → Network or database endpoint issue
- `Failed to query` → Database query or permissions issue

## Test Variations

### Test 1: Query only messages
```bash
aws lambda invoke \
  --function-name hermes-data-sandbox-chimera-cdc-reader \
  --profile data-sandbox-sso-administrator-access \
  --region us-east-1 \
  --cli-binary-format raw-in-base64-out \
  --payload '{"limit": 10, "query_messages": true, "query_prompts": false}' \
  /tmp/lambda-response.json && cat /tmp/lambda-response.json | jq .
```

### Test 2: Query only prompts
```bash
aws lambda invoke \
  --function-name hermes-data-sandbox-chimera-cdc-reader \
  --profile data-sandbox-sso-administrator-access \
  --region us-east-1 \
  --cli-binary-format raw-in-base64-out \
  --payload '{"limit": 10, "query_messages": false, "query_prompts": true}' \
  /tmp/lambda-response.json && cat /tmp/lambda-response.json | jq .
```

### Test 3: Larger dataset
```bash
aws lambda invoke \
  --function-name hermes-data-sandbox-chimera-cdc-reader \
  --profile data-sandbox-sso-administrator-access \
  --region us-east-1 \
  --cli-binary-format raw-in-base64-out \
  --payload '{"limit": 50}' \
  /tmp/lambda-response.json && cat /tmp/lambda-response.json | jq .
```

## Troubleshooting

### Issue: Lambda still returns "Hello World"

**Solution:**
1. Check Lambda update status:
```bash
aws lambda get-function \
  --function-name hermes-data-sandbox-chimera-cdc-reader \
  --profile data-sandbox-sso-administrator-access \
  --region us-east-1 \
  --query 'Configuration.{LastUpdateStatus:LastUpdateStatus,ImageUri:ImageUri}' \
  --output table
```

2. If `LastUpdateStatus` is "InProgress", wait 1-2 minutes
3. If image URI doesn't match, run update-function-code again

### Issue: "Failed to assume cross-account role"

**Check IAM permissions:**
```bash
# Verify the Lambda role has AssumeRole permission
aws iam get-role-policy \
  --role-name hermes-data-sandbox-chimera-cdc-reader-lambda \
  --policy-name hermes-data-sandbox-chimera-cdc-reader-policy \
  --profile data-sandbox-sso-administrator-access \
  --region us-east-1
```

**Expected:** Should include `sts:AssumeRole` action with the Chimera role ARN.

### Issue: "Database connection failed"

**Possible causes:**
1. **Cross-account role doesn't exist in Chimera account** (533267194638)
2. **Database endpoint is unreachable** - Check VPC/security groups
3. **External ID mismatch** - Verify "hermes-sandbox-chimera-access"

**Verify cross-account role exists:**
```bash
# This will fail if you don't have access to the Chimera account
# Ask someone with access to verify the role exists:
# arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro
```

### Issue: Database query succeeds but returns 0 records

**Possible causes:**
1. Tables are empty in the database
2. Partition filtering (tables are partitioned by affiliate_id)

**Check if data exists:**
- Contact the Chimera team to verify data exists in:
  - `example_messages` table
  - `follow_up_prompts` table

## Rollback (If Needed)

### Option 1: Revert to old Lambda code

```bash
cd terraform/accounts/data-sandbox
git checkout main -- main.tf
git checkout main -- ../../modules/compute/lambda/main.tf
terraform apply -target=module.chimera_cdc_reader_lambda
```

### Option 2: Use previous Docker image

```bash
# List available images
aws ecr describe-images \
  --repository-name hermes-data-sandbox-chimera-cdc-reader \
  --profile data-sandbox-sso-administrator-access \
  --region us-east-1 \
  --query 'sort_by(imageDetails, &imagePushedAt)[-5:]' \
  --output table

# Update to specific image
aws lambda update-function-code \
  --function-name hermes-data-sandbox-chimera-cdc-reader \
  --profile data-sandbox-sso-administrator-access \
  --region us-east-1 \
  --image-uri 851725615284.dkr.ecr.us-east-1.amazonaws.com/hermes-data-sandbox-chimera-cdc-reader:v20251010-233531-61e44e8
```

## Connection Details (Reference)

- **Cross-account role:** `arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro`
- **External ID:** `hermes-sandbox-chimera-access`
- **Database endpoint:** `shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com`
- **Database name:** `chimera`
- **Database user:** `chimera_data_eng_ro` (read-only)
- **Port:** `5432`
- **Tables:**
  - `example_messages` - Conversation messages
  - `follow_up_prompts` - Follow-up consent requests

## Success Criteria

✅ Lambda invokes without errors
✅ Logs show successful cross-account role assumption
✅ Logs show successful database connection
✅ Response contains data from both tables
✅ Response format matches expected JSON structure

## Next Steps After Success

1. Test with different payload parameters
2. Monitor CloudWatch metrics for performance
3. Create PR to merge `chimera-lambda-cdc-access` branch to main
4. Document any findings or issues
5. Consider adding:
   - Error handling improvements
   - Retry logic
   - Additional tables
   - Data transformation logic

---

**Branch:** `chimera-lambda-cdc-access`
**Commit:** `79b0116` (Fix: Remove AWS_REGION from Lambda env vars)
**Files changed:** 5 files, 520 insertions, 20 deletions
