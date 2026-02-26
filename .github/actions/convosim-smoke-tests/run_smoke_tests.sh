#!/usr/bin/env bash
set -euo pipefail

# ConvoSim Lambda Smoke Tests
# Runs smoke tests against all endpoints defined in smoke_test_config.yml
#
# Required environment variables:
#   INVOCATION_METHOD  - "curl" or "lambda-invoke"
#   FUNCTION_NAME      - Lambda function name
#   ENVIRONMENT        - Deployment environment (e.g. ctl-dev)
#   AWS_REGION         - AWS region
#   RUN_ID             - GitHub Actions run ID
#   CONFIG_FILE        - Path to smoke_test_config.yml

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
CONFIG_PATH="${REPO_ROOT}/${CONFIG_FILE}"
PAYLOADS_DIR="$(dirname "$CONFIG_PATH")/payloads"

echo "=========================================="
echo "ConvoSim Smoke Tests"
echo "=========================================="
echo "Method:      ${INVOCATION_METHOD}"
echo "Function:    ${FUNCTION_NAME}"
echo "Environment: ${ENVIRONMENT}"
echo "Region:      ${AWS_REGION}"
echo "Run ID:      ${RUN_ID}"
echo "Config:      ${CONFIG_PATH}"
echo "=========================================="

# ─── Auth setup (curl mode only) ─────────────────────────────────────────────
# DEPRECATED(curl): This entire block is only needed for curl mode, which
# authenticates via Function URL + API key retrieved from SSM/Secrets Manager.
# Target architecture is lambda-invoke (direct invocation behind API Gateway,
# as used by preprod). When removing curl support:
#   1. Delete this auth block (FUNCTION_URL, API_KEY, SSM, Secrets Manager)
#   2. Delete the curl branch in the invocation section below
#   3. Remove the "curl" option from action.yml invocation-method input
#   4. Remove ssm:GetParameter and secretsmanager:GetSecretValue IAM
#      permissions from ctl-dev and ctl-prod workflow comments

FUNCTION_URL=""
API_KEY=""

if [ "$INVOCATION_METHOD" == "curl" ]; then
  echo ""
  echo "Setting up authentication for curl mode..."

  # Get Lambda Function URL
  FUNCTION_URL=$(aws lambda get-function-url-config \
    --function-name "${FUNCTION_NAME}" \
    --query 'FunctionUrl' \
    --output text)

  if [ -z "$FUNCTION_URL" ] || [ "$FUNCTION_URL" == "None" ]; then
    echo "❌ Failed to get Lambda Function URL"
    exit 1
  fi
  echo "✅ Function URL: ${FUNCTION_URL}"

  # Get Router API Key ARN from SSM
  WORKSPACE="${ENVIRONMENT}-${AWS_REGION}"
  API_KEY_ARN=$(aws ssm get-parameter \
    --name "/${WORKSPACE}/api/v1/router/router_api_key_arn" \
    --query 'Parameter.Value' \
    --output text)

  if [ -z "$API_KEY_ARN" ]; then
    echo "❌ Failed to get API Key ARN from SSM"
    exit 1
  fi
  echo "✅ API Key ARN retrieved"

  # Get actual API Key from Secrets Manager
  API_KEY=$(aws secretsmanager get-secret-value \
    --secret-id "${API_KEY_ARN}" \
    --query 'SecretString' \
    --output text)

  if [ -z "$API_KEY" ]; then
    echo "❌ Failed to get API Key from Secrets Manager"
    exit 1
  fi
  echo "✅ API Key retrieved"
fi

# ─── Read endpoints from config ──────────────────────────────────────────────

ENDPOINTS=$(yq -r '.endpoints | keys | .[]' "$CONFIG_PATH")
TOTAL=0
PASSED=0
FAILED=0
RESULTS_JSON="{}"
SUMMARY_LINES=""

for ENDPOINT_NAME in $ENDPOINTS; do
  TOTAL=$((TOTAL + 1))
  echo ""
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
  echo "Testing: ${ENDPOINT_NAME}"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

  # Read config for this endpoint
  EP_PATH=$(yq -r ".endpoints.${ENDPOINT_NAME}.path" "$CONFIG_PATH")
  EP_PAYLOAD_FILE=$(yq -r ".endpoints.${ENDPOINT_NAME}.payload_file" "$CONFIG_PATH")
  EP_TIMEOUT=$(yq -r ".endpoints.${ENDPOINT_NAME}.timeout_seconds" "$CONFIG_PATH")
  EP_EXPECTED_STATUS=$(yq -r ".endpoints.${ENDPOINT_NAME}.validation.status_code" "$CONFIG_PATH")
  EP_BODY_TYPE=$(yq -r ".endpoints.${ENDPOINT_NAME}.validation.body_type" "$CONFIG_PATH")
  EP_JQ_CHECK=$(yq -r ".endpoints.${ENDPOINT_NAME}.validation.body_jq_check // \"\"" "$CONFIG_PATH")

  echo "Path:    ${EP_PATH}"
  echo "Payload: ${EP_PAYLOAD_FILE}"
  echo "Timeout: ${EP_TIMEOUT}s"

  # Prepare payload with RUN_ID substitution
  PAYLOAD_SRC="${PAYLOADS_DIR}/${EP_PAYLOAD_FILE}"
  PAYLOAD_TMP="/tmp/smoke_test_payload_${ENDPOINT_NAME}.json"
  sed "s/__RUN_ID__/${RUN_ID}/g" "$PAYLOAD_SRC" > "$PAYLOAD_TMP"

  # ─── Invoke endpoint ─────────────────────────────────────────────────────

  TEST_PASSED=false
  FAIL_REASON=""

  if [ "$INVOCATION_METHOD" == "curl" ]; then
    # DEPRECATED(curl): Remove this branch when migrating to lambda-invoke
    # curl mode: HTTP request to Function URL
    HTTP_RESPONSE=$(curl -s -w "\n%{http_code}" \
      -u "token:${API_KEY}" \
      -X POST \
      -H "Content-Type: application/json" \
      -d @"$PAYLOAD_TMP" \
      "${FUNCTION_URL}${EP_PATH#/}" \
      --max-time "$EP_TIMEOUT") || true

    HTTP_STATUS=$(echo "$HTTP_RESPONSE" | tail -n1)
    RESPONSE_BODY=$(echo "$HTTP_RESPONSE" | sed '$d')

    echo "HTTP Status: ${HTTP_STATUS}"

    if [ -z "$HTTP_STATUS" ] || ! [[ "$HTTP_STATUS" =~ ^[0-9]+$ ]]; then
      FAIL_REASON="Request failed (timeout or connection error)"
    elif [ "$HTTP_STATUS" -eq "$EP_EXPECTED_STATUS" ]; then
      TEST_PASSED=true
    else
      FAIL_REASON="Expected HTTP ${EP_EXPECTED_STATUS}, got ${HTTP_STATUS}"
      if [ "$HTTP_STATUS" -eq 401 ]; then
        FAIL_REASON="Authentication error (401) - check router_api_key secret permissions"
      elif [ "$HTTP_STATUS" -eq 500 ]; then
        FAIL_REASON="Internal Server Error (500) - check CloudWatch logs: /aws/lambda/${FUNCTION_NAME}"
      fi
    fi

  elif [ "$INVOCATION_METHOD" == "lambda-invoke" ]; then
    # lambda-invoke mode: wrap payload in API Gateway proxy event
    APIGW_EVENT_TMP="/tmp/smoke_test_event_${ENDPOINT_NAME}.json"
    python3 -c "
import json, sys
payload_file, ep_path, output_file = sys.argv[1], sys.argv[2], sys.argv[3]
with open(payload_file) as f:
    body = json.load(f)
event = {
    'path': ep_path,
    'httpMethod': 'POST',
    'headers': {'Content-Type': 'application/json'},
    'body': json.dumps(body),
    'isBase64Encoded': False,
    'requestContext': {}
}
with open(output_file, 'w') as f:
    json.dump(event, f)
" "$PAYLOAD_TMP" "$EP_PATH" "$APIGW_EVENT_TMP"

    RESPONSE_FILE="/tmp/smoke_test_response_${ENDPOINT_NAME}.json"
    INVOKE_EXIT=0
    INVOKE_OUTPUT=$(aws lambda invoke \
      --function-name "${FUNCTION_NAME}" \
      --payload "fileb://${APIGW_EVENT_TMP}" \
      --cli-read-timeout "$EP_TIMEOUT" \
      "$RESPONSE_FILE" 2>&1) || INVOKE_EXIT=$?

    if [ "$INVOKE_EXIT" -ne 0 ]; then
      FAIL_REASON="aws lambda invoke failed (exit ${INVOKE_EXIT}): ${INVOKE_OUTPUT}"
    elif echo "$INVOKE_OUTPUT" | grep -q '"FunctionError"'; then
      FAIL_REASON="Lambda function error - check CloudWatch logs: /aws/lambda/${FUNCTION_NAME}"
      RESPONSE_BODY=$(cat "$RESPONSE_FILE" 2>/dev/null || echo "No response")
    else
      RESPONSE=$(cat "$RESPONSE_FILE")
      HTTP_STATUS=$(echo "$RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin).get('statusCode',''))" 2>/dev/null || echo "")
      RESPONSE_BODY=$(echo "$RESPONSE" | python3 -c "import sys,json; print(json.load(sys.stdin).get('body',''))" 2>/dev/null || echo "")

      echo "Lambda statusCode: ${HTTP_STATUS}"

      if [ -z "$HTTP_STATUS" ] || ! [[ "$HTTP_STATUS" =~ ^[0-9]+$ ]]; then
        FAIL_REASON="Lambda returned no statusCode - unexpected response format"
      elif [ "$HTTP_STATUS" -eq "$EP_EXPECTED_STATUS" ]; then
        TEST_PASSED=true
      else
        FAIL_REASON="Expected statusCode ${EP_EXPECTED_STATUS}, got ${HTTP_STATUS}"
      fi
    fi
  else
    FAIL_REASON="Unknown invocation method: ${INVOCATION_METHOD}"
  fi

  # ─── Validate response body ──────────────────────────────────────────────

  if [ "$TEST_PASSED" == "true" ]; then
    # Check body type
    if [ "$EP_BODY_TYPE" == "json_array" ]; then
      if ! echo "$RESPONSE_BODY" | python3 -c "import json,sys; data=json.load(sys.stdin); assert isinstance(data, list)" 2>/dev/null; then
        TEST_PASSED=false
        FAIL_REASON="Expected JSON array response, got something else"
      fi
    elif [ "$EP_BODY_TYPE" == "json_object" ]; then
      if ! echo "$RESPONSE_BODY" | python3 -c "import json,sys; data=json.load(sys.stdin); assert isinstance(data, dict)" 2>/dev/null; then
        TEST_PASSED=false
        FAIL_REASON="Expected JSON object response, got something else"
      fi
    fi
  fi

  if [ "$TEST_PASSED" == "true" ] && [ -n "$EP_JQ_CHECK" ]; then
    if ! echo "$RESPONSE_BODY" | jq -e "$EP_JQ_CHECK" > /dev/null 2>&1; then
      TEST_PASSED=false
      FAIL_REASON="jq assertion failed: ${EP_JQ_CHECK}"
    fi
  fi

  # ─── Record result ───────────────────────────────────────────────────────

  if [ "$TEST_PASSED" == "true" ]; then
    echo "✅ ${ENDPOINT_NAME} PASSED!"
    PASSED=$((PASSED + 1))
    RESULTS_JSON=$(echo "$RESULTS_JSON" | jq --arg k "$ENDPOINT_NAME" '. + {($k): "passed"}')
    SUMMARY_LINES="${SUMMARY_LINES}| ${EP_PATH} | ✅ PASSED |"$'\n'
  else
    echo "❌ ${ENDPOINT_NAME} FAILED - ${FAIL_REASON}"
    echo "Response preview: $(echo "$RESPONSE_BODY" | head -c 300)"
    FAILED=$((FAILED + 1))
    RESULTS_JSON=$(echo "$RESULTS_JSON" | jq --arg k "$ENDPOINT_NAME" --arg r "$FAIL_REASON" '. + {($k): ("failed: " + $r)}')
    SUMMARY_LINES="${SUMMARY_LINES}| ${EP_PATH} | ❌ FAILED - ${FAIL_REASON} |"$'\n'
  fi
done

# ─── Output results ────────────────────────────────────────────────────────

echo ""
echo "=========================================="
echo "Results: ${PASSED}/${TOTAL} passed, ${FAILED} failed"
echo "=========================================="

# Build markdown summary
SUMMARY="| Endpoint | Result |"$'\n'"| --- | --- |"$'\n'"${SUMMARY_LINES}"

# Set outputs (use delimiter for multiline)
{
  echo "results<<SMOKE_EOF"
  echo "$RESULTS_JSON"
  echo "SMOKE_EOF"
} >> "$GITHUB_OUTPUT"

{
  echo "summary<<SMOKE_SUMMARY_EOF"
  echo "$SUMMARY"
  echo "SMOKE_SUMMARY_EOF"
} >> "$GITHUB_OUTPUT"

# Exit with failure if any test failed
if [ "$FAILED" -gt 0 ]; then
  exit 1
fi
