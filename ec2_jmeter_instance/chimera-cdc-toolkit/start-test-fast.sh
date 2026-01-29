#!/bin/bash
# Start JMeter CDC test (HIGH throughput - every 5 seconds)
set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/config.sh"

echo "=== Starting Chimera CDC Test (FAST MODE) ==="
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

echo "Starting JMeter test (HIGH throughput)..."
echo "  - Inserts 3 rows per table every 5 seconds"
echo "  - 12x faster than normal mode"
echo "  - Tables: follow_up_prompts, follow_ups, follow_up_attempts"
echo ""

# Create a modified JMX with faster loop (5 second delay instead of 60)
COMMAND_ID=$(aws ssm send-command \
    --profile "$AWS_PROFILE" \
    --region "$AWS_REGION" \
    --instance-ids "$INSTANCE_ID" \
    --document-name "AWS-RunShellScript" \
    --comment "Start JMeter CDC test (FAST)" \
    --parameters "commands=[
        \"sed 's/<stringProp name=\\\"ConstantTimer.delay\\\">60000</<stringProp name=\\\"ConstantTimer.delay\\\">5000</g' $JMX_FILE > /home/ec2-user/fast-test.jmx\",
        \"nohup $JMETER_PATH -n -t /home/ec2-user/fast-test.jmx -Jdb.host=$DB_HOST -Jdb.name=$DB_NAME -Jdb.user=$DB_USER -Jdb.pass='$DB_PASS' -l /home/ec2-user/results-fast.jtl -j /home/ec2-user/jmeter-fast.log > /home/ec2-user/jmeter-output.log 2>&1 &\",
        \"sleep 2\",
        \"pgrep -f jmeter && echo 'JMeter (FAST) started successfully' || echo 'ERROR: JMeter failed to start'\"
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
echo "FAST test is running. Use ./check-status.sh to monitor."
echo "Use ./stop-test.sh to stop."
