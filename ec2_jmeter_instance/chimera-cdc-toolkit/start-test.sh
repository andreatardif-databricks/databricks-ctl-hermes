#!/bin/bash
# Start JMeter CDC test (normal throughput - every 60 seconds)
set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/config.sh"

echo "=== Starting Chimera CDC Test ==="
echo "Instance: $INSTANCE_ID"
echo "Database: $DB_HOST"
echo ""

# Get password
echo "Fetching database password..."
DB_PASS=$(get_db_password)

if [ -z "$DB_PASS" ]; then
    echo "ERROR: Could not fetch database password"
    exit 1
fi

echo "Starting JMeter test (normal throughput)..."
echo "  - Inserts 3 rows per table every 60 seconds"
echo "  - Tables: follow_up_prompts, follow_ups, follow_up_attempts"
echo ""

COMMAND_ID=$(aws ssm send-command \
    --profile "$AWS_PROFILE" \
    --region "$AWS_REGION" \
    --instance-ids "$INSTANCE_ID" \
    --document-name "AWS-RunShellScript" \
    --comment "Start JMeter CDC test" \
    --parameters "commands=[
        \"nohup $JMETER_PATH -n -t $JMX_FILE -Jdb.host=$DB_HOST -Jdb.name=$DB_NAME -Jdb.user=$DB_USER -Jdb.pass='$DB_PASS' -l /home/ec2-user/results.jtl -j /home/ec2-user/jmeter.log > /home/ec2-user/jmeter-output.log 2>&1 &\",
        \"sleep 2\",
        \"pgrep -f jmeter && echo 'JMeter started successfully' || echo 'ERROR: JMeter failed to start'\"
    ]" \
    --output text \
    --query 'Command.CommandId')

echo "Command ID: $COMMAND_ID"
sleep 5

# Get result
RESULT=$(aws ssm list-command-invocations \
    --profile "$AWS_PROFILE" \
    --region "$AWS_REGION" \
    --command-id "$COMMAND_ID" \
    --details \
    --query 'CommandInvocations[0].CommandPlugins[0].Output' \
    --output text)

echo ""
echo "$RESULT"
echo ""
echo "Test is running in background. Use ./check-status.sh to monitor."
echo "Use ./stop-test.sh to stop."
