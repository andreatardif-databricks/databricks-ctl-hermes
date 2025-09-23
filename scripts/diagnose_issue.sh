#!/bin/bash
# scripts/diagnose_issue.sh
#
# Step-by-step diagnosis to find exactly where the problem is

echo "🔍 Diagnosing Cross-Account Database Issue"
echo "========================================"

# Known working configuration from our earlier tests
CROSS_ACCOUNT_ROLE_ARN="arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
EXTERNAL_ID="hermes-sandbox-chimera-access"
DB_ENDPOINT="shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
DB_PORT="5432"
DB_NAME="chimera"
DB_USER="chimera_data_eng_ro"
REGION="us-east-1"

echo "Configuration:"
echo "  Role: $CROSS_ACCOUNT_ROLE_ARN"
echo "  External ID: $EXTERNAL_ID"
echo "  Database: $DB_USER@$DB_ENDPOINT:$DB_PORT/$DB_NAME"
echo ""

# Step 1: Check current AWS identity
echo "Step 1: Checking current AWS identity..."
CURRENT_IDENTITY=$(aws sts get-caller-identity 2>&1)
if [ $? -eq 0 ]; then
    echo "✅ AWS credentials are working"
    echo "   Current identity: $(echo "$CURRENT_IDENTITY" | jq -r '.Arn // .UserId' 2>/dev/null || echo "$CURRENT_IDENTITY")"
else
    echo "❌ AWS credentials not working: $CURRENT_IDENTITY"
    echo "   Fix: aws configure or set AWS_PROFILE"
    exit 1
fi
echo ""

# Step 2: Test role assumption with external ID
echo "Step 2: Testing role assumption with external ID..."
ROLE_RESULT=$(aws sts assume-role \
    --role-arn "$CROSS_ACCOUNT_ROLE_ARN" \
    --role-session-name "diagnosis-$(date +%s)" \
    --external-id "$EXTERNAL_ID" \
    --region "$REGION" \
    --output json 2>&1)

if echo "$ROLE_RESULT" | jq -e '.Credentials.AccessKeyId' >/dev/null 2>&1; then
    echo "✅ Role assumption successful"
    
    # Extract credentials
    export AWS_ACCESS_KEY_ID=$(echo "$ROLE_RESULT" | jq -r '.Credentials.AccessKeyId')
    export AWS_SECRET_ACCESS_KEY=$(echo "$ROLE_RESULT" | jq -r '.Credentials.SecretAccessKey')
    export AWS_SESSION_TOKEN=$(echo "$ROLE_RESULT" | jq -r '.Credentials.SessionToken')
    
    echo "   New identity: $(echo "$ROLE_RESULT" | jq -r '.AssumedRoleUser.AssumedRoleId')"
    
else
    echo "❌ Role assumption failed"
    echo "   Error: $ROLE_RESULT"
    echo ""
    echo "Possible causes:"
    echo "  - External ID mismatch"
    echo "  - Role doesn't exist in chimera account"
    echo "  - Trust policy doesn't allow your account"
    echo "  - Network connectivity issues"
    exit 1
fi
echo ""

# Step 3: Test token generation
echo "Step 3: Testing database auth token generation..."
TOKEN_RESULT=$(aws rds generate-db-auth-token \
    --hostname "$DB_ENDPOINT" \
    --port "$DB_PORT" \
    --region "$REGION" \
    --username "$DB_USER" 2>&1)

if [ $? -eq 0 ] && [ -n "$TOKEN_RESULT" ]; then
    echo "✅ Auth token generation successful"
    echo "   Token length: ${#TOKEN_RESULT} characters"
    echo "   Token sample: ${TOKEN_RESULT:0:30}..."
    DB_TOKEN="$TOKEN_RESULT"
else
    echo "❌ Auth token generation failed"
    echo "   Error: $TOKEN_RESULT"
    exit 1
fi
echo ""

# Step 4: Test basic connectivity
echo "Step 4: Testing network connectivity to database..."
if command -v nc >/dev/null; then
    if nc -z "$DB_ENDPOINT" "$DB_PORT" 2>/dev/null; then
        echo "✅ Network connectivity to database successful"
    else
        echo "❌ Cannot reach database endpoint"
        echo "   This could be a network/firewall issue"
    fi
else
    echo "⚠️  nc command not available, skipping network test"
fi
echo ""

# Step 5: Test database connection
echo "Step 5: Testing database connection..."
DB_CONNECT_RESULT=$(PGPASSWORD="$DB_TOKEN" psql \
    --host="$DB_ENDPOINT" \
    --port="$DB_PORT" \
    --username="$DB_USER" \
    --dbname="$DB_NAME" \
    --command="SELECT 'Connection successful' as status, current_user, current_database();" \
    2>&1)

if [ $? -eq 0 ]; then
    echo "✅ Database connection successful"
    echo "   Result:"
    echo "$DB_CONNECT_RESULT" | grep -v "status\|---\|^$" | head -3 | sed 's/^/     /'
else
    echo "❌ Database connection failed"
    echo "   Error details:"
    echo "$DB_CONNECT_RESULT" | sed 's/^/     /'
    echo ""
    echo "Possible causes:"
    echo "  - Database user doesn't exist"
    echo "  - IAM authentication not enabled for user"
    echo "  - Database user lacks IAM privileges"
    echo "  - SSL/connection configuration issues"
    exit 1
fi
echo ""

# Step 6: Test table access
echo "Step 6: Testing affiliate table access..."
TABLE_RESULT=$(PGPASSWORD="$DB_TOKEN" psql \
    --host="$DB_ENDPOINT" \
    --port="$DB_PORT" \
    --username="$DB_USER" \
    --dbname="$DB_NAME" \
    --tuples-only \
    --quiet \
    --command="SELECT COUNT(*) FROM affiliate;" \
    2>&1)

if [ $? -eq 0 ]; then
    echo "✅ Affiliate table access successful"
    echo "   Row count: $(echo "$TABLE_RESULT" | tr -d ' ')"
else
    echo "❌ Affiliate table access failed"
    echo "   Error: $TABLE_RESULT"
    echo ""
    echo "Possible causes:"
    echo "  - Table doesn't exist"
    echo "  - User lacks SELECT permission on table"
    echo "  - Schema/search_path issues"
fi

echo ""
echo "🏁 Diagnosis complete!"
echo "========================"
