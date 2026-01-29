#!/bin/bash
# Continuously watch database row counts (refreshes every 10 seconds)
# Press Ctrl+C to stop
set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/config.sh"

echo "=== Watching Database Counts (Ctrl+C to stop) ==="
echo "Refreshing every 10 seconds..."
echo ""

DB_PASS=$(get_db_password)

while true; do
    TIMESTAMP=$(date '+%H:%M:%S')

    COMMAND_ID=$(aws ssm send-command \
        --profile "$AWS_PROFILE" \
        --region "$AWS_REGION" \
        --instance-ids "$INSTANCE_ID" \
        --document-name "AWS-RunShellScript" \
        --parameters "commands=[
            \"PGPASSWORD='$DB_PASS' psql -h $DB_HOST -U $DB_USER -d $DB_NAME -t -c \\\"SELECT 'prompts=' || COUNT(*) || ' | followups=' || (SELECT COUNT(*) FROM follow_ups WHERE affiliate_id='dedryrun') || ' | attempts=' || (SELECT COUNT(*) FROM follow_up_attempts WHERE affiliate_id='dedryrun') FROM follow_up_prompts WHERE affiliate_id='dedryrun';\\\"\"
        ]" \
        --output text \
        --query 'Command.CommandId' 2>/dev/null)

    sleep 4

    RESULT=$(aws ssm list-command-invocations \
        --profile "$AWS_PROFILE" \
        --region "$AWS_REGION" \
        --command-id "$COMMAND_ID" \
        --details \
        --query 'CommandInvocations[0].CommandPlugins[0].Output' \
        --output text 2>/dev/null | tr -d ' ')

    echo "[$TIMESTAMP] $RESULT"

    sleep 6
done
