#!/bin/bash
# Debug script to test external ID issue

echo "🔍 Debugging External ID Issue"
echo "=============================="

# Test with verbose AWS output to see exactly what's happening
CROSS_ACCOUNT_ROLE_ARN="arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
EXTERNAL_ID="hermes-sandbox-chimera-access"
REGION="us-east-1"

echo "📋 Testing role assumption with external ID..."
echo "   Role ARN: $CROSS_ACCOUNT_ROLE_ARN"
echo "   External ID: $EXTERNAL_ID"
echo ""

# Test 1: Without external ID (should fail)
echo "🚫 Test 1: Attempting role assumption WITHOUT external ID (should fail)..."
aws sts assume-role \
    --role-arn "$CROSS_ACCOUNT_ROLE_ARN" \
    --role-session-name "test-no-external-id" \
    --region "$REGION" \
    --output json 2>&1 || echo "✅ Expected failure - role correctly requires external ID"

echo ""

# Test 2: With wrong external ID (should fail)
echo "🚫 Test 2: Attempting role assumption with WRONG external ID (should fail)..."
aws sts assume-role \
    --role-arn "$CROSS_ACCOUNT_ROLE_ARN" \
    --role-session-name "test-wrong-external-id" \
    --external-id "wrong-external-id" \
    --region "$REGION" \
    --output json 2>&1 || echo "✅ Expected failure - wrong external ID rejected"

echo ""

# Test 3: With correct external ID (should work)
echo "✅ Test 3: Attempting role assumption with CORRECT external ID..."
RESULT=$(aws sts assume-role \
    --role-arn "$CROSS_ACCOUNT_ROLE_ARN" \
    --role-session-name "test-correct-external-id" \
    --external-id "$EXTERNAL_ID" \
    --region "$REGION" \
    --output json 2>&1)

if echo "$RESULT" | jq -r '.Credentials.AccessKeyId' >/dev/null 2>&1; then
    echo "✅ SUCCESS! Role assumption with correct external ID worked"
    echo "   Session ID: $(echo "$RESULT" | jq -r '.AssumedRoleUser.AssumedRoleId')"
    echo "   Access Key: $(echo "$RESULT" | jq -r '.Credentials.AccessKeyId' | cut -c1-8)..."
    
    # Test if we can use these credentials
    export AWS_ACCESS_KEY_ID=$(echo "$RESULT" | jq -r '.Credentials.AccessKeyId')
    export AWS_SECRET_ACCESS_KEY=$(echo "$RESULT" | jq -r '.Credentials.SecretAccessKey')
    export AWS_SESSION_TOKEN=$(echo "$RESULT" | jq -r '.Credentials.SessionToken')
    
    echo ""
    echo "🔐 Testing assumed role capabilities..."
    echo "   Current identity:"
    aws sts get-caller-identity
    
else
    echo "❌ FAILED! Role assumption with correct external ID failed"
    echo "   Error: $RESULT"
fi
