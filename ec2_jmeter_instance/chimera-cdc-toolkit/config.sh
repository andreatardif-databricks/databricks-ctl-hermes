#!/bin/bash
# Configuration for Chimera CDC Demo
# Source this file in other scripts: source ./config.sh

export INSTANCE_ID="i-0f3beb29057d0ed44"
export AWS_PROFILE="data-sandbox"
export AWS_REGION="us-east-1"

# Database config
export DB_HOST="shared-chimera-dev-backend.cluster-cbysgk6e0u2x.us-east-1.rds.amazonaws.com"
export DB_NAME="chimera_backend"
export DB_USER="synthetic_data_eng_rw"
export DB_SECRET="chimera-dev/db-user/synthetic_data_eng_rw"

# JMeter paths
export JMETER_PATH="/opt/apache-jmeter-5.6.3/bin/jmeter"
export JMX_FILE="/home/ec2-user/Chimera_FollowUp_CDC_Dedryrun_parameterized.jmx"

# Get DB password from Secrets Manager (preprod account)
get_db_password() {
    aws secretsmanager get-secret-value \
        --profile preprod \
        --region us-east-1 \
        --secret-id "$DB_SECRET" \
        --query "SecretString" \
        --output text | jq -r '.password'
}
