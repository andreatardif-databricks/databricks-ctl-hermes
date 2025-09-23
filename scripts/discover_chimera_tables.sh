#!/bin/bash
# scripts/discover_chimera_tables.sh
#
# Script to discover available tables and schemas in the Chimera database
# This will help us create comprehensive tests

set -e

echo "🔍 Discovering Chimera Database Structure"
echo "========================================"

# Configuration from our implementation
CROSS_ACCOUNT_ROLE_ARN="arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro"
EXTERNAL_ID="hermes-sandbox-chimera-access"
DB_ENDPOINT="shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
DB_PORT="5432"
DB_NAME="chimera"
DB_USER="chimera_data_eng_ro"
REGION="us-east-1"

echo "📊 Connecting to database to discover structure..."

# Assume role and get credentials
echo "🔐 Assuming cross-account role..."
TEMP_CREDS=$(aws sts assume-role \
    --role-arn "$CROSS_ACCOUNT_ROLE_ARN" \
    --role-session-name "hermes-discovery-$(date +%s)" \
    --external-id "$EXTERNAL_ID" \
    --region "$REGION" \
    --output json 2>&1)

if [ $? -ne 0 ]; then
    echo "❌ Failed to assume role: $TEMP_CREDS"
    exit 1
fi

# Set credentials
export AWS_ACCESS_KEY_ID=$(echo "$TEMP_CREDS" | jq -r '.Credentials.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SessionToken')

# Generate auth token
echo "🎫 Generating database auth token..."
DB_TOKEN=$(aws rds generate-db-auth-token \
    --hostname "$DB_ENDPOINT" \
    --port "$DB_PORT" \
    --region "$REGION" \
    --username "$DB_USER" 2>&1)

if [ $? -ne 0 ]; then
    echo "❌ Failed to generate token: $DB_TOKEN"
    exit 1
fi

echo "✅ Connected! Discovering database structure..."
echo ""

# Function to run SQL and capture output
run_sql() {
    local sql="$1"
    local description="$2"
    
    echo "📋 $description"
    PGPASSWORD="$DB_TOKEN" psql \
        --host="$DB_ENDPOINT" \
        --port="$DB_PORT" \
        --username="$DB_USER" \
        --dbname="$DB_NAME" \
        --tuples-only \
        --quiet \
        --command="$sql" 2>/dev/null || echo "   (Query failed or no results)"
    echo ""
}

# Discover database information
run_sql "SELECT current_user, current_database(), version();" "Current connection info:"

run_sql "SELECT schemaname FROM pg_catalog.pg_tables GROUP BY schemaname ORDER BY schemaname;" "Available schemas:"

run_sql "SELECT schemaname, tablename, tableowner FROM pg_catalog.pg_tables WHERE schemaname NOT IN ('information_schema', 'pg_catalog') ORDER BY schemaname, tablename LIMIT 20;" "Available tables (first 20):"

run_sql "SELECT table_schema, table_name, column_name, data_type FROM information_schema.columns WHERE table_schema NOT IN ('information_schema', 'pg_catalog') ORDER BY table_schema, table_name, ordinal_position LIMIT 50;" "Table columns (first 50):"

run_sql "SELECT schemaname, tablename, attname, n_distinct, correlation FROM pg_stats WHERE schemaname NOT IN ('information_schema', 'pg_catalog') ORDER BY schemaname, tablename LIMIT 20;" "Table statistics (first 20):"

echo "🎯 Summary for Test Creation"
echo "============================"
echo "Copy the table and schema information above to create targeted tests."
echo ""
echo "Example test queries you could create:"
echo "1. Row count validation: SELECT COUNT(*) FROM schema.table_name;"
echo "2. Data sampling: SELECT * FROM schema.table_name LIMIT 5;"
echo "3. Schema validation: SELECT column_name, data_type FROM information_schema.columns WHERE table_name = 'your_table';"
echo "4. Permission testing: Check if you can access specific tables/columns"
echo ""
echo "Share this output and I'll help create comprehensive tests!"
