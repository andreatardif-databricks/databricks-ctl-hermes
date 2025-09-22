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

if [ ! -f terraform.tfstate ]; then
    echo "❌ Terraform state not found. Please run 'terraform apply' first."
    exit 1
fi

CONNECTION_INFO=$(terraform output -json chimera_connection_info)
if [ $? -ne 0 ]; then
    echo "❌ Failed to get connection info from Terraform outputs"
    echo "   Make sure you've run 'terraform apply' successfully"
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
TEMP_CREDS=$(aws sts assume-role \
    --role-arn "$CROSS_ACCOUNT_ROLE_ARN" \
    --role-session-name "hermes-test-$(date +%s)" \
    --external-id "$EXTERNAL_ID" \
    --region "$REGION" \
    --output json 2>/dev/null)

if [ $? -eq 0 ]; then
    echo "✅ Successfully assumed cross-account role"
else
    echo "❌ Failed to assume cross-account role"
    echo "   This could mean:"
    echo "   - The chimera account ID is incorrect"
    echo "   - The cross-account role doesn't exist in chimera account"
    echo "   - The trust policy doesn't allow this account"
    echo "   - The external ID doesn't match"
    exit 1
fi

# Test 2: Auth token generation
echo "🎫 Test 2: Testing database auth token generation..."

# Set temporary credentials
export AWS_ACCESS_KEY_ID=$(echo "$TEMP_CREDS" | jq -r '.Credentials.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SessionToken')

DB_TOKEN=$(aws rds generate-db-auth-token \
    --hostname "$DB_ENDPOINT" \
    --port "$DB_PORT" \
    --region "$REGION" \
    --username "$DB_USER" 2>/dev/null)

if [ $? -eq 0 ]; then
    echo "✅ Successfully generated database auth token"
else
    echo "❌ Failed to generate database auth token"
    echo "   This could mean:"
    echo "   - The database endpoint is incorrect"
    echo "   - The cross-account role doesn't have rds:generate-db-auth-token permission"
    exit 1
fi

# Test 3: Database connection
echo "🔌 Test 3: Testing database connection..."

# Attempt database connection
PGPASSWORD="$DB_TOKEN" psql \
    --host="$DB_ENDPOINT" \
    --port="$DB_PORT" \
    --username="$DB_USER" \
    --dbname="$DB_NAME" \
    --command="SELECT current_user, current_database(), version();" \
    2>/dev/null

if [ $? -eq 0 ]; then
    echo "🎉 SUCCESS! Full database connection established"
    echo ""
    echo "✨ You can now connect to the chimera database using:"
    echo "   - The generated shell script from terraform output"
    echo "   - The Python connection class"
    echo "   - Manual connection with generated auth tokens"
else
    echo "❌ Database connection failed"
    echo "   This could mean:"
    echo "   - The database endpoint is incorrect"
    echo "   - The database user doesn't exist"
    echo "   - The database user doesn't have IAM authentication enabled"
    echo "   - Network connectivity issues"
fi

echo ""
echo "🏁 Test completed"
