#!/bin/bash
# scripts/test_chimera_correct_flow.sh
#
# Correct two-step cross-account database access test
# Step 1: Assume local data-sandbox role
# Step 2: Use that role to assume chimera cross-account role with external ID

set -e

echo "🧪 Chimera Cross-Account Database Test (Correct Flow)"
echo "==================================================="

# Configuration
LOCAL_ROLE_ARN="arn:aws:iam::851725615284:role/hermes-data-sandbox-chimera-db-access"
CHIMERA_ROLE_ARN="arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
EXTERNAL_ID="hermes-sandbox-chimera-access"
DB_ENDPOINT="shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
DB_PORT="5432"
DB_NAME="chimera"
DB_USER="chimera_data_eng_ro"
REGION="us-east-1"

echo "📋 Two-step authentication flow:"
echo "   Step 1: Assume data-sandbox role: $LOCAL_ROLE_ARN"
echo "   Step 2: Use that role to assume chimera role: $CHIMERA_ROLE_ARN"
echo "   External ID: $EXTERNAL_ID"
echo ""

# Step 1: Assume the local data-sandbox role
echo "🔐 Step 1: Assuming local data-sandbox role..."
LOCAL_CREDS=$(aws sts assume-role \
    --role-arn "$LOCAL_ROLE_ARN" \
    --role-session-name "hermes-local-$(date +%s)" \
    --region "$REGION" \
    --output json 2>&1)

if [ $? -eq 0 ]; then
    echo "✅ Local role assumption successful"
    
    # Set the local role credentials
    export AWS_ACCESS_KEY_ID=$(echo "$LOCAL_CREDS" | jq -r '.Credentials.AccessKeyId')
    export AWS_SECRET_ACCESS_KEY=$(echo "$LOCAL_CREDS" | jq -r '.Credentials.SecretAccessKey')
    export AWS_SESSION_TOKEN=$(echo "$LOCAL_CREDS" | jq -r '.Credentials.SessionToken')
    
    echo "   Local session ID: $(echo "$LOCAL_CREDS" | jq -r '.AssumedRoleUser.AssumedRoleId')"
    
else
    echo "❌ Local role assumption failed: $LOCAL_CREDS"
    echo ""
    echo "🔍 This could mean:"
    echo "   - Your AWS credentials don't have permission to assume the data-sandbox role"
    echo "   - The role doesn't exist or isn't properly configured"
    echo "   - AWS profile/credentials not configured correctly"
    exit 1
fi

# Step 2: Use the local role to assume the chimera cross-account role
echo "🌉 Step 2: Assuming chimera cross-account role with external ID..."
CHIMERA_CREDS=$(aws sts assume-role \
    --role-arn "$CHIMERA_ROLE_ARN" \
    --role-session-name "hermes-chimera-$(date +%s)" \
    --external-id "$EXTERNAL_ID" \
    --region "$REGION" \
    --output json 2>&1)

if [ $? -eq 0 ]; then
    echo "✅ Cross-account role assumption successful"
    
    # Set the chimera role credentials
    export AWS_ACCESS_KEY_ID=$(echo "$CHIMERA_CREDS" | jq -r '.Credentials.AccessKeyId')
    export AWS_SECRET_ACCESS_KEY=$(echo "$CHIMERA_CREDS" | jq -r '.Credentials.SecretAccessKey')
    export AWS_SESSION_TOKEN=$(echo "$CHIMERA_CREDS" | jq -r '.Credentials.SessionToken')
    
    echo "   Chimera session ID: $(echo "$CHIMERA_CREDS" | jq -r '.AssumedRoleUser.AssumedRoleId')"
    
else
    echo "❌ Cross-account role assumption failed: $CHIMERA_CREDS"
    echo ""
    echo "🔍 This could mean:"
    echo "   - The external ID doesn't match"
    echo "   - The chimera role doesn't trust the data-sandbox role"
    echo "   - The chimera role doesn't exist"
    echo "   - Network connectivity issues"
    exit 1
fi

# Step 3: Generate database auth token
echo "🎫 Step 3: Generating database auth token..."
DB_TOKEN=$(aws rds generate-db-auth-token \
    --hostname "$DB_ENDPOINT" \
    --port "$DB_PORT" \
    --region "$REGION" \
    --username "$DB_USER" 2>&1)

if [ $? -eq 0 ]; then
    echo "✅ Database auth token generated successfully"
    echo "   Token length: ${#DB_TOKEN} characters"
else
    echo "❌ Database auth token generation failed: $DB_TOKEN"
    exit 1
fi

# Step 4: Test database connection
echo "🔌 Step 4: Testing database connection..."
CONNECTION_TEST=$(PGPASSWORD="$DB_TOKEN" psql \
    --host="$DB_ENDPOINT" \
    --port="$DB_PORT" \
    --username="$DB_USER" \
    --dbname="$DB_NAME" \
    --command="SELECT current_user, current_database();" \
    2>&1)

if [ $? -eq 0 ]; then
    echo "✅ Database connection successful"
    echo "   Connected as: $(echo "$CONNECTION_TEST" | grep -v "current_user\|---\|^$" | head -1 | tr -d ' ')"
else
    echo "❌ Database connection failed: $CONNECTION_TEST"
    exit 1
fi

# Step 5: Test affiliate table access
echo "🏢 Step 5: Testing affiliate table access..."
AFFILIATE_COUNT=$(PGPASSWORD="$DB_TOKEN" psql \
    --host="$DB_ENDPOINT" \
    --port="$DB_PORT" \
    --username="$DB_USER" \
    --dbname="$DB_NAME" \
    --tuples-only \
    --quiet \
    --command="SELECT COUNT(*) FROM affiliate;" \
    2>&1)

if [ $? -eq 0 ]; then
    echo "✅ Affiliate table accessible"
    echo "   Total affiliates: $(echo $AFFILIATE_COUNT | tr -d ' ')"
    
    # Test sample data
    echo "📊 Step 6: Retrieving sample affiliate data..."
    SAMPLE_DATA=$(PGPASSWORD="$DB_TOKEN" psql \
        --host="$DB_ENDPOINT" \
        --port="$DB_PORT" \
        --username="$DB_USER" \
        --dbname="$DB_NAME" \
        --command="SELECT id, region_id, LEFT(name, 20) as name_preview FROM affiliate LIMIT 3;" \
        2>&1)
    
    if [ $? -eq 0 ]; then
        echo "✅ Sample data retrieved successfully"
        echo "   Preview:"
        echo "$SAMPLE_DATA" | head -8 | sed 's/^/     /'
        
        echo ""
        echo "🎉🎉🎉 ALL TESTS PASSED! 🎉🎉🎉"
        echo ""
        echo "✨ Complete success with correct two-step flow:"
        echo "   ✅ Local data-sandbox role assumption"
        echo "   ✅ Cross-account chimera role assumption (with external ID)"
        echo "   ✅ Database auth token generation"
        echo "   ✅ PostgreSQL connection established"
        echo "   ✅ Affiliate table data access confirmed"
        echo ""
        echo "🚀 The external ID validation is working correctly!"
        echo "📊 Your cross-account database access is fully operational!"
        
    else
        echo "⚠️  Sample data query failed: $SAMPLE_DATA"
    fi
else
    echo "❌ Affiliate table not accessible: $AFFILIATE_COUNT"
fi
