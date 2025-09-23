#!/bin/bash
# scripts/test_chimera_simple.sh
#
# Simple test script that bypasses the hanging tofu output issue
# and directly tests the affiliate table

set -e

echo "🧪 Chimera Cross-Account Database Test (Simple)"
echo "=============================================="

# Known working configuration
CROSS_ACCOUNT_ROLE_ARN="arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
EXTERNAL_ID="hermes-sandbox-chimera-access"
DB_ENDPOINT="shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
DB_PORT="5432"
DB_NAME="chimera"
DB_USER="chimera_data_eng_ro"
REGION="us-east-1"

echo "📋 Configuration:"
echo "   Database: $DB_USER@$DB_ENDPOINT:$DB_PORT/$DB_NAME"
echo "   Role: $CROSS_ACCOUNT_ROLE_ARN"
echo ""

# Test 1: Role assumption
echo "🔐 Test 1: Cross-account role assumption..."
TEMP_CREDS=$(aws sts assume-role \
    --role-arn "$CROSS_ACCOUNT_ROLE_ARN" \
    --role-session-name "hermes-simple-test-$(date +%s)" \
    --external-id "$EXTERNAL_ID" \
    --region "$REGION" \
    --output json 2>&1)

if [ $? -eq 0 ]; then
    echo "✅ Role assumption successful"
else
    echo "❌ Role assumption failed: $TEMP_CREDS"
    exit 1
fi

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
    echo "✅ Auth token generation successful"
    echo "   Token length: ${#DB_TOKEN} characters"
else
    echo "❌ Auth token generation failed: $DB_TOKEN"
    exit 1
fi

# Test 3: Basic database connection
echo "🔌 Test 3: Database connection..."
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

# Test 4: Affiliate table access
echo "🏢 Test 4: Affiliate table access..."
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
    
    # Test 5: Sample data query
    echo "📊 Test 5: Sample affiliate data..."
    SAMPLE_DATA=$(PGPASSWORD="$DB_TOKEN" psql \
        --host="$DB_ENDPOINT" \
        --port="$DB_PORT" \
        --username="$DB_USER" \
        --dbname="$DB_NAME" \
        --command="SELECT id, region_id, name FROM affiliate LIMIT 3;" \
        2>&1)
    
    if [ $? -eq 0 ]; then
        echo "✅ Sample data retrieved successfully"
        echo "   Preview:"
        echo "$SAMPLE_DATA" | head -8 | sed 's/^/     /'
        
        # Test 6: Regional analysis
        echo "🌍 Test 6: Regional analysis..."
        REGION_STATS=$(PGPASSWORD="$DB_TOKEN" psql \
            --host="$DB_ENDPOINT" \
            --port="$DB_PORT" \
            --username="$DB_USER" \
            --dbname="$DB_NAME" \
            --command="SELECT region_id, COUNT(*) as count FROM affiliate GROUP BY region_id ORDER BY count DESC LIMIT 5;" \
            2>&1)
        
        if [ $? -eq 0 ]; then
            echo "✅ Regional analysis successful"
            echo "   Top regions:"
            echo "$REGION_STATS" | head -8 | sed 's/^/     /'
            
            echo ""
            echo "🎉🎉🎉 ALL TESTS PASSED! 🎉🎉🎉"
            echo ""
            echo "✨ Complete success breakdown:"
            echo "   ✅ Cross-account role assumption"
            echo "   ✅ RDS auth token generation"  
            echo "   ✅ PostgreSQL database connection"
            echo "   ✅ Affiliate table data access"
            echo "   ✅ Sample data queries"
            echo "   ✅ Analytical queries (GROUP BY, aggregations)"
            echo ""
            echo "🚀 Your cross-account database integration is fully operational!"
            echo "📈 You can now:"
            echo "   • Query affiliate data for analytics and reporting"
            echo "   • Build automated data pipelines"  
            echo "   • Create dashboards and visualizations"
            echo "   • Run complex SQL analytics across regions"
            
        else
            echo "⚠️  Regional analysis failed: $REGION_STATS"
        fi
    else
        echo "⚠️  Sample data query failed: $SAMPLE_DATA"
    fi
else
    echo "❌ Affiliate table not accessible: $AFFILIATE_COUNT"
    exit 1
fi
