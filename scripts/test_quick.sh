#!/bin/bash
# Quick test script that doesn't rely on hanging tofu output

echo "🚀 Quick Cross-Account Database Test"
echo "===================================="

# Hardcoded values from our known configuration
CROSS_ACCOUNT_ROLE_ARN="arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
EXTERNAL_ID="hermes-sandbox-chimera-access"
DB_ENDPOINT="shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
DB_PORT="5432"
DB_NAME="chimera"
DB_USER="chimera_data_eng_ro"
REGION="us-east-1"

echo "📋 Testing with known configuration:"
echo "   Role: $CROSS_ACCOUNT_ROLE_ARN"
echo "   Database: $DB_USER@$DB_ENDPOINT:$DB_PORT/$DB_NAME"
echo ""

# Test 1: Role assumption
echo "🔐 Test 1: Cross-account role assumption..."
TEMP_CREDS=$(aws sts assume-role \
    --role-arn "$CROSS_ACCOUNT_ROLE_ARN" \
    --role-session-name "hermes-test-$(date +%s)" \
    --external-id "$EXTERNAL_ID" \
    --region "$REGION" \
    --output json 2>&1)

if [ $? -eq 0 ]; then
    echo "✅ Role assumption: SUCCESS"
    
    # Test 2: Auth token generation
    echo "🎫 Test 2: Database auth token generation..."
    
    export AWS_ACCESS_KEY_ID=$(echo "$TEMP_CREDS" | jq -r '.Credentials.AccessKeyId')
    export AWS_SECRET_ACCESS_KEY=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SecretAccessKey')
    export AWS_SESSION_TOKEN=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SessionToken')
    
    DB_TOKEN=$(aws rds generate-db-auth-token \
        --hostname "$DB_ENDPOINT" \
        --port "$DB_PORT" \
        --region "$REGION" \
        --username "$DB_USER" 2>&1)
    
    if [ $? -eq 0 ]; then
        echo "✅ Auth token generation: SUCCESS"
        
        # Test 3: Database connection
        echo "🔌 Test 3: Database connection..."
        
        DB_RESULT=$(PGPASSWORD="$DB_TOKEN" psql \
            --host="$DB_ENDPOINT" \
            --port="$DB_PORT" \
            --username="$DB_USER" \
            --dbname="$DB_NAME" \
            --command="SELECT current_user, current_database(), 'Connection successful!' as status;" \
            2>&1)
        
        if [ $? -eq 0 ]; then
            echo "✅ Database connection: SUCCESS"
            echo ""
            echo "📊 Query result:"
            echo "$DB_RESULT" | tail -n +3 | head -n 5
            echo ""
            echo "🎉🎉🎉 ALL TESTS PASSED! 🎉🎉🎉"
            echo ""
            echo "Your cross-account database access is working perfectly!"
        else
            echo "❌ Database connection: FAILED"
            echo "Error: $DB_RESULT"
        fi
    else
        echo "❌ Auth token generation: FAILED"
        echo "Error: $DB_TOKEN"
    fi
else
    echo "❌ Role assumption: FAILED"
    echo "Error: $TEMP_CREDS"
fi
