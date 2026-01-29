#!/bin/bash
# Stop psql CDC test
set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/config.sh"

echo "=== Stopping CDC Test ==="

COMMAND_ID=$(aws ssm send-command \
    --profile "$AWS_PROFILE" \
    --region "$AWS_REGION" \
    --instance-ids "$INSTANCE_ID" \
    --document-name "AWS-RunShellScript" \
    --comment "Stop CDC test" \
    --parameters 'commands=["pkill -f cdc-test.sh && echo \"CDC test stopped\" || echo \"CDC test was not running\"", "pkill -f jmeter && echo \"JMeter stopped\" || true"]' \
    --output text \
    --query 'Command.CommandId')

sleep 3

RESULT=$(aws ssm list-command-invocations \
    --profile "$AWS_PROFILE" \
    --region "$AWS_REGION" \
    --command-id "$COMMAND_ID" \
    --details \
    --query 'CommandInvocations[0].CommandPlugins[0].Output' \
    --output text)

echo "$RESULT"
