#!/bin/bash
# connect_to_chimera.sh - Script to connect to Chimera database from data-sandbox account
#
# This script assumes the cross-account role and connects to the PostgreSQL database
# using IAM authentication (no passwords required)

set -e  # Exit on any error

# Configuration
CROSS_ACCOUNT_ROLE_ARN="${cross_account_role_arn}"
EXTERNAL_ID="${external_id}"
REGION="${region}"
DB_ENDPOINT="${database_endpoint}"
DB_PORT="${database_port}"
DB_NAME="${database_name}"
DB_USER="${database_user}"

echo "🔐 Assuming cross-account role..."
TEMP_CREDS=$(aws sts assume-role \
    --role-arn "$CROSS_ACCOUNT_ROLE_ARN" \
    --role-session-name "hermes-db-access-$(date +%s)" \
    --external-id "$EXTERNAL_ID" \
    --region "$REGION" \
    --output json)

if [ $? -ne 0 ]; then
    echo "❌ Failed to assume cross-account role"
    echo "   Role ARN: $CROSS_ACCOUNT_ROLE_ARN"
    echo "   External ID: $EXTERNAL_ID"
    exit 1
fi

# Extract temporary credentials
export AWS_ACCESS_KEY_ID=$(echo "$TEMP_CREDS" | jq -r '.Credentials.AccessKeyId')
export AWS_SECRET_ACCESS_KEY=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SecretAccessKey')
export AWS_SESSION_TOKEN=$(echo "$TEMP_CREDS" | jq -r '.Credentials.SessionToken')

echo "✅ Successfully assumed cross-account role"

echo "🎫 Generating database auth token..."
DB_TOKEN=$(aws rds generate-db-auth-token \
    --hostname "$DB_ENDPOINT" \
    --port "$DB_PORT" \
    --region "$REGION" \
    --username "$DB_USER")

if [ $? -ne 0 ]; then
    echo "❌ Failed to generate database auth token"
    exit 1
fi

echo "✅ Generated database auth token"

# Test connection
echo "🔌 Testing database connection..."
PGPASSWORD="$DB_TOKEN" psql \
    --host="$DB_ENDPOINT" \
    --port="$DB_PORT" \
    --username="$DB_USER" \
    --dbname="$DB_NAME" \
    --command="SELECT current_user, current_database(), version();"

if [ $? -eq 0 ]; then
    echo "🎉 Successfully connected to Chimera database!"
    echo ""
    echo "To connect interactively, run:"
    echo "PGPASSWORD=\"$DB_TOKEN\" psql --host=\"$DB_ENDPOINT\" --port=\"$DB_PORT\" --username=\"$DB_USER\" --dbname=\"$DB_NAME\""
    echo ""
    echo "⚠️  Note: Auth token expires in 15 minutes"
else
    echo "❌ Failed to connect to database"
    exit 1
fi
