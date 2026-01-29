#!/bin/bash
# Stop JMeter CDC test
set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/config.sh"

echo "=== Stopping JMeter Test ==="

COMMAND_ID=$(aws ssm send-command \
    --profile "$AWS_PROFILE" \
    --region "$AWS_REGION" \
    --instance-ids "$INSTANCE_ID" \
    --document-name "AWS-RunShellScript" \
    --comment "Stop JMeter" \
    --parameters 'commands=["pkill -f jmeter && echo \"JMeter stopped\" || echo \"JMeter was not running\""]' \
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
