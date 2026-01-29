#!/bin/bash
# Start CDC test using psql (simpler than JMeter, more reliable)
set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/config.sh"

INTERVAL=${1:-60}  # Default 60 seconds, can pass arg for faster

echo "=== Starting Chimera CDC Test (psql) ==="
echo "Instance: $INSTANCE_ID"
echo "Interval: ${INTERVAL} seconds"
echo ""

DB_PASS=$(get_db_password)

if [ -z "$DB_PASS" ]; then
    echo "ERROR: Could not fetch database password"
    exit 1
fi

echo "Creating CDC test script on remote host..."

# Create the script content locally, then base64 encode to avoid escaping issues
SCRIPT_CONTENT=$(cat <<EOF
#!/bin/bash
export PGPASSWORD='$DB_PASS'
DB_HOST='$DB_HOST'
DB_USER='$DB_USER'
DB_NAME='$DB_NAME'

while true; do
    echo "[\$(date '+%Y-%m-%d %H:%M:%S')] Running CDC inserts..."

    # Insert follow_up_prompts
    psql -h \$DB_HOST -U \$DB_USER -d \$DB_NAME -c "
    INSERT INTO follow_up_prompts (id, affiliate_id, conversation_id, texter_id, offered, name, consented, availability, language)
    SELECT gen_random_uuid(), 'dedryrun', gen_random_uuid(), gen_random_uuid(),
           (random() > 0.3),
           (ARRAY['Alex','Jordan','Taylor','Casey','Morgan'])[floor(random()*5+1)],
           (ARRAY[true, false, NULL])[floor(random()*3+1)],
           (ARRAY['morning','afternoon','evening','anytime'])[floor(random()*4+1)],
           (ARRAY['en','es','fr'])[floor(random()*3+1)]
    FROM generate_series(1, 3);" 2>&1 | grep -E '(INSERT|ERROR)' || true

    # Insert follow_ups (need valid followup_prompt_id)
    psql -h \$DB_HOST -U \$DB_USER -d \$DB_NAME -c "
    INSERT INTO follow_ups (id, affiliate_id, followup_prompt_id, texter_id, source_conversation_id, scheduled_for, context, status)
    SELECT gen_random_uuid(), 'dedryrun', fp.id, fp.texter_id, gen_random_uuid(),
           now() + (random() * interval '7 days'),
           (ARRAY['scheduled','follow_up','check_in'])[floor(random()*3+1)],
           (ARRAY['pending','completed','cancelled'])[floor(random()*3+1)]
    FROM follow_up_prompts fp
    WHERE fp.affiliate_id = 'dedryrun'
    ORDER BY random() LIMIT 3;" 2>&1 | grep -E '(INSERT|ERROR)' || true

    # Insert follow_up_attempts (need valid followup_id)
    psql -h \$DB_HOST -U \$DB_USER -d \$DB_NAME -c "
    INSERT INTO follow_up_attempts (id, affiliate_id, followup_id, conversation_id, status, notes)
    SELECT gen_random_uuid(), 'dedryrun', fu.id, gen_random_uuid(),
           (ARRAY['success','no_answer','busy','wrong_number'])[floor(random()*4+1)],
           (ARRAY['Left voicemail','Spoke briefly','No answer after 3 rings',NULL])[floor(random()*4+1)]
    FROM follow_ups fu
    WHERE fu.affiliate_id = 'dedryrun'
    ORDER BY random() LIMIT 3;" 2>&1 | grep -E '(INSERT|ERROR)' || true

    echo "[\$(date '+%Y-%m-%d %H:%M:%S')] Sleeping $INTERVAL seconds..."
    sleep $INTERVAL
done
EOF
)

# Base64 encode the script
ENCODED_SCRIPT=$(echo "$SCRIPT_CONTENT" | base64)

echo "Deploying and starting test..."

COMMAND_ID=$(aws ssm send-command \
    --profile "$AWS_PROFILE" \
    --region "$AWS_REGION" \
    --instance-ids "$INSTANCE_ID" \
    --document-name "AWS-RunShellScript" \
    --comment "Start psql CDC test" \
    --parameters "commands=[
        \"echo '$ENCODED_SCRIPT' | base64 -d > /home/ec2-user/cdc-test.sh\",
        \"chmod +x /home/ec2-user/cdc-test.sh\",
        \"pkill -f cdc-test.sh 2>/dev/null || true\",
        \"nohup /home/ec2-user/cdc-test.sh > /home/ec2-user/cdc-test.log 2>&1 &\",
        \"sleep 2\",
        \"pgrep -f cdc-test.sh && echo 'CDC test started successfully' || echo 'ERROR: Failed to start'\"
    ]" \
    --output text \
    --query 'Command.CommandId')

echo "Command ID: $COMMAND_ID"
sleep 8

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
echo "Test running. Use ./check-status.sh to monitor."
echo "Use ./stop-psql-test.sh to stop."
