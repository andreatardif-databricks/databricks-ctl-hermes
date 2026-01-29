#!/bin/bash
# Check CDC test status and database row counts
set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/config.sh"

echo "=== Chimera CDC Test Status ==="
echo ""

# Get password for DB check
DB_PASS=$(get_db_password)

COMMAND_ID=$(aws ssm send-command \
    --profile "$AWS_PROFILE" \
    --region "$AWS_REGION" \
    --instance-ids "$INSTANCE_ID" \
    --document-name "AWS-RunShellScript" \
    --comment "Check CDC test status" \
    --parameters "commands=[
        \"echo '=== CDC Test Process ==='\",
        \"pgrep -f cdc-test.sh > /dev/null && echo 'RUNNING' || echo 'STOPPED'\",
        \"echo\",
        \"echo '=== Latest Log (last 5 lines) ==='\",
        \"tail -5 /home/ec2-user/cdc-test.log 2>/dev/null || echo 'No log file'\",
        \"echo\",
        \"echo '=== Database Row Counts (dedryrun affiliate) ==='\",
        \"PGPASSWORD='$DB_PASS' psql -h $DB_HOST -U $DB_USER -d $DB_NAME -t -c \\\"SELECT 'follow_up_prompts: ' || COUNT(*) FROM follow_up_prompts WHERE affiliate_id='dedryrun';\\\"\",
        \"PGPASSWORD='$DB_PASS' psql -h $DB_HOST -U $DB_USER -d $DB_NAME -t -c \\\"SELECT 'follow_ups: ' || COUNT(*) FROM follow_ups WHERE affiliate_id='dedryrun';\\\"\",
        \"PGPASSWORD='$DB_PASS' psql -h $DB_HOST -U $DB_USER -d $DB_NAME -t -c \\\"SELECT 'follow_up_attempts: ' || COUNT(*) FROM follow_up_attempts WHERE affiliate_id='dedryrun';\\\"\"
    ]" \
    --output text \
    --query 'Command.CommandId')

sleep 5

RESULT=$(aws ssm list-command-invocations \
    --profile "$AWS_PROFILE" \
    --region "$AWS_REGION" \
    --command-id "$COMMAND_ID" \
    --details \
    --query 'CommandInvocations[0].CommandPlugins[0].Output' \
    --output text)

echo "$RESULT"
