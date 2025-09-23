#!/bin/bash
# scripts/test_chimera_connection.sh
#
# Test script to verify cross-account database access
# This script will be updated by Terraform outputs

set -e

echo "🧪 Testing Chimera Cross-Account Database Access"
echo "================================================="

# Check prerequisites
echo "📋 Checking prerequisites..."

# Check if jq is installed
if ! command -v jq &> /dev/null; then
    echo "❌ jq is required but not installed. Please install jq first."
    exit 1
fi

# Check if psql is installed
if ! command -v psql &> /dev/null; then
    echo "❌ PostgreSQL client (psql) is required but not installed."
    echo "   Install with: brew install postgresql (macOS) or apt-get install postgresql-client (Ubuntu)"
    exit 1
fi

# Check AWS CLI
if ! command -v aws &> /dev/null; then
    echo "❌ AWS CLI is required but not installed."
    exit 1
fi

echo "✅ All prerequisites met"

# Get connection details from Terraform outputs
echo "📊 Getting connection details from Terraform..."

cd "$(dirname "$0")/../terraform/accounts/data-sandbox"

echo "   Working directory: $(pwd)"
echo "   Checking for OpenTofu state..."

CONNECTION_INFO=$(timeout 30 tofu output -json chimera_connection_info 2>&1)
TOFU_EXIT_CODE=$?

if [ $TOFU_EXIT_CODE -eq 0 ]; then
    echo "✅ Successfully retrieved connection info"
elif [ $TOFU_EXIT_CODE -eq 124 ]; then
    echo "❌ Timeout getting connection info (30s limit exceeded)"
    echo "   This might indicate backend connectivity issues"
    exit 1
else
    echo "❌ Failed to get connection info from OpenTofu"
    echo "   Error output: $CONNECTION_INFO"
    echo "   Make sure you've run 'tofu apply' successfully"
    exit 1
fi

# Extract connection details
CROSS_ACCOUNT_ROLE_ARN=$(echo "$CONNECTION_INFO" | jq -r '.cross_account_role_arn')
DB_ENDPOINT=$(echo "$CONNECTION_INFO" | jq -r '.database_endpoint')
DB_PORT=$(echo "$CONNECTION_INFO" | jq -r '.database_port')
DB_NAME=$(echo "$CONNECTION_INFO" | jq -r '.database_name')
DB_USER=$(echo "$CONNECTION_INFO" | jq -r '.database_user')
REGION=$(echo "$CONNECTION_INFO" | jq -r '.region')
EXTERNAL_ID=$(echo "$CONNECTION_INFO" | jq -r '.external_id')

echo "📝 Connection Details:"
echo "   Role ARN: $CROSS_ACCOUNT_ROLE_ARN"
echo "   Endpoint: $DB_ENDPOINT"
echo "   Database: $DB_NAME"
echo "   User: $DB_USER"
echo ""

# Test 1: Role assumption
echo "🔐 Test 1: Testing cross-account role assumption..."
echo "   Role ARN: $CROSS_ACCOUNT_ROLE_ARN"
echo "   External ID: $EXTERNAL_ID"

TEMP_CREDS=$(aws sts assume-role \
    --role-arn "$CROSS_ACCOUNT_ROLE_ARN" \
    --role-session-name "hermes-test-$(date +%s)" \
    --external-id "$EXTERNAL_ID" \
    --region "$REGION" \
    --output json 2>&1)

ASSUME_ROLE_EXIT_CODE=$?

if [ $ASSUME_ROLE_EXIT_CODE -eq 0 ]; then
    echo "✅ Successfully assumed cross-account role"
    # Extract and show session info
    ASSUMED_ROLE_USER=$(echo "$TEMP_CREDS" | jq -r '.AssumedRoleUser.AssumedRoleId // "unknown"')
    echo "   Session ID: $ASSUMED_ROLE_USER"
else
    echo "❌ Failed to assume cross-account role"
    echo "📋 Error details:"
    echo "$TEMP_CREDS"
    echo ""
    echo "🔍 This could mean:"
    echo "   - The chimera account ID is incorrect"
    echo "   - The cross-account role doesn't exist in chimera account"
    echo "   - The trust policy doesn't allow this account"
    echo "   - The external ID doesn't match"
    echo "   - AWS credentials are not configured properly"
    exit 1
fi

# Test 2: Auth token generation
echo "🎫 Test 2: Testing database auth token generation..."

# Set temporary credentials
export AWS_ACCESS_KEY_ID=$(echo "$TEMP_CREDS" | jq -r '.Credentials.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SessionToken')

echo "   Endpoint: $DB_ENDPOINT"
echo "   Username: $DB_USER"

DB_TOKEN=$(aws rds generate-db-auth-token \
    --hostname "$DB_ENDPOINT" \
    --port "$DB_PORT" \
    --region "$REGION" \
    --username "$DB_USER" 2>&1)

TOKEN_EXIT_CODE=$?

if [ $TOKEN_EXIT_CODE -eq 0 ]; then
    echo "✅ Successfully generated database auth token"
    TOKEN_LENGTH=${#DB_TOKEN}
    echo "   Token length: $TOKEN_LENGTH characters"
    echo "   Token preview: ${DB_TOKEN:0:20}...${DB_TOKEN: -10}"
else
    echo "❌ Failed to generate database auth token"
    echo "📋 Error details:"
    echo "$DB_TOKEN"
    echo ""
    echo "🔍 This could mean:"
    echo "   - The database endpoint is incorrect"
    echo "   - The cross-account role doesn't have rds:generate-db-auth-token permission"
    echo "   - The region is incorrect"
    exit 1
fi

# Test 3: Database connection
echo "🔌 Test 3: Testing database connection..."

# Attempt database connection with verbose output
echo "   Connecting to: $DB_USER@$DB_ENDPOINT:$DB_PORT/$DB_NAME"
DB_RESULT=$(PGPASSWORD="$DB_TOKEN" psql \
    --host="$DB_ENDPOINT" \
    --port="$DB_PORT" \
    --username="$DB_USER" \
    --dbname="$DB_NAME" \
    --command="SELECT current_user, current_database(), version();" \
    2>&1)

DB_EXIT_CODE=$?

if [ $DB_EXIT_CODE -eq 0 ]; then
    echo "✅ Database connection successful!"
    echo "📊 Basic connection query result:"
    echo "$DB_RESULT" | grep -v "current_user\|---\|^$" | head -3
    
    # Test 4: Table access validation
    echo ""
    echo "📋 Test 4: Testing affiliate table access..."
    
    # Test table existence and structure
    echo "   Checking table structure..."
    TABLE_STRUCTURE=$(PGPASSWORD="$DB_TOKEN" psql \
        --host="$DB_ENDPOINT" \
        --port="$DB_PORT" \
        --username="$DB_USER" \
        --dbname="$DB_NAME" \
        --tuples-only \
        --quiet \
        --command="SELECT column_name, data_type, is_nullable FROM information_schema.columns WHERE table_name = 'affiliate' ORDER BY ordinal_position;" \
        2>&1)
    
    if [ $? -eq 0 ] && [ -n "$TABLE_STRUCTURE" ]; then
        echo "✅ affiliate table structure accessible"
        echo "   Columns found:"
        echo "$TABLE_STRUCTURE" | sed 's/^/     /'
        
        # Test data access
        echo "   Testing data access..."
        ROW_COUNT=$(PGPASSWORD="$DB_TOKEN" psql \
            --host="$DB_ENDPOINT" \
            --port="$DB_PORT" \
            --username="$DB_USER" \
            --dbname="$DB_NAME" \
            --tuples-only \
            --quiet \
            --command="SELECT COUNT(*) FROM affiliate;" \
            2>&1)
        
        if [ $? -eq 0 ]; then
            echo "✅ affiliate table data accessible"
            echo "   Total rows: $(echo $ROW_COUNT | tr -d ' ')"
            
            # Test sample data retrieval
            echo "   Retrieving sample data..."
            SAMPLE_DATA=$(PGPASSWORD="$DB_TOKEN" psql \
                --host="$DB_ENDPOINT" \
                --port="$DB_PORT" \
                --username="$DB_USER" \
                --dbname="$DB_NAME" \
                --command="SELECT id, region_id, name, created_at FROM affiliate ORDER BY created_at DESC LIMIT 3;" \
                2>&1)
            
            if [ $? -eq 0 ]; then
                echo "✅ affiliate sample data retrieved"
                echo "   Sample records:"
                echo "$SAMPLE_DATA" | head -10 | sed 's/^/     /'
                
                # Test specific column access
                echo "   Testing region analysis..."
                REGION_STATS=$(PGPASSWORD="$DB_TOKEN" psql \
                    --host="$DB_ENDPOINT" \
                    --port="$DB_PORT" \
                    --username="$DB_USER" \
                    --dbname="$DB_NAME" \
                    --tuples-only \
                    --quiet \
                    --command="SELECT region_id, COUNT(*) as affiliate_count FROM affiliate GROUP BY region_id ORDER BY affiliate_count DESC LIMIT 5;" \
                    2>&1)
                
                if [ $? -eq 0 ]; then
                    echo "✅ affiliate analytics queries working"
                    echo "   Top regions by affiliate count:"
                    echo "$REGION_STATS" | sed 's/^/     /'
                    
                    TABLE_TEST_STATUS="✅ PASSED"
                else
                    echo "❌ Analytics queries failed"
                    TABLE_TEST_STATUS="⚠️  PARTIAL"
                fi
            else
                echo "❌ Sample data retrieval failed"
                TABLE_TEST_STATUS="⚠️  PARTIAL"
            fi
        else
            echo "❌ Row count query failed: $ROW_COUNT"
            TABLE_TEST_STATUS="⚠️  PARTIAL"
        fi
    else
        echo "❌ affiliate table not accessible or doesn't exist"
        echo "   Error: $TABLE_STRUCTURE"
        TABLE_TEST_STATUS="❌ FAILED"
    fi
    
    echo ""
    if [ "$TABLE_TEST_STATUS" = "✅ PASSED" ]; then
        echo "🎉 🎉 🎉 ALL TESTS PASSED! 🎉 🎉 🎉"
        echo ""
        echo "✨ Your cross-account database access is working perfectly!"
        echo "   ✅ Role assumption successful"
        echo "   ✅ Auth token generation successful" 
        echo "   ✅ Database connection successful"
        echo "   ✅ affiliate table fully accessible"
        echo "   ✅ Data queries and analytics working"
        echo ""
        echo "🚀 You can now:"
        echo "   - Query affiliate data across regions"
        echo "   - Run analytics on affiliate creation patterns"
        echo "   - Access all affiliate table columns safely"
        echo "   - Use the generated connection scripts for automation"
    else
        echo "⚠️  PARTIAL SUCCESS - Connection works but table access has issues"
        echo "   ✅ Cross-account authentication working"
        echo "   ✅ Database connection established"
        echo "   ⚠️  affiliate table access: $TABLE_TEST_STATUS"
    fi
    
    TEST_STATUS="✅ PASSED"
else
    echo "❌ Database connection FAILED!"
    echo "📋 Error details:"
    echo "$DB_RESULT"
    echo ""
    echo "🔍 This could mean:"
    echo "   - The database endpoint is incorrect"
    echo "   - The database user doesn't exist"
    echo "   - The database user doesn't have IAM authentication enabled"
    echo "   - Network connectivity issues"
    echo "   - Firewall/security group restrictions"
    
    TEST_STATUS="❌ FAILED"
fi

echo ""
echo "════════════════════════════════════════════════"
echo "🏁 TEST SUMMARY: $TEST_STATUS"
echo "════════════════════════════════════════════════"

# Exit with appropriate code
exit $DB_EXIT_CODE
