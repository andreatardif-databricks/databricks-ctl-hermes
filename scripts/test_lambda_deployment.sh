#!/bin/bash
# scripts/test_lambda_deployment.sh
#
# Test script for the cross-account Lambda database access

echo "🚀 Testing Lambda Cross-Account Database Access"
echo "=============================================="

FUNCTION_NAME="hermes-chimera-db-access"
OUTPUT_FILE="lambda_response.json"

# Test 1: Count all affiliates
echo "📊 Test 1: Count all affiliates..."
aws lambda invoke \
    --function-name "$FUNCTION_NAME" \
    --payload '{"query_type":"count"}' \
    "$OUTPUT_FILE" 2>/dev/null

if [ $? -eq 0 ]; then
    echo "✅ Lambda invocation successful"
    echo "📋 Response:"
    cat "$OUTPUT_FILE" | jq .
    echo ""
else
    echo "❌ Lambda invocation failed"
    exit 1
fi

# Test 2: Regional summary
echo "🌍 Test 2: Regional affiliate summary..."
aws lambda invoke \
    --function-name "$FUNCTION_NAME" \
    --payload '{"query_type":"regional_summary"}' \
    "$OUTPUT_FILE" 2>/dev/null

if [ $? -eq 0 ]; then
    echo "✅ Regional summary successful"
    echo "📋 Response:"
    cat "$OUTPUT_FILE" | jq .
    echo ""
else
    echo "❌ Regional summary failed"
fi

# Test 3: Recent affiliates
echo "⏰ Test 3: Recent affiliates..."
aws lambda invoke \
    --function-name "$FUNCTION_NAME" \
    --payload '{"query_type":"recent_affiliates"}' \
    "$OUTPUT_FILE" 2>/dev/null

if [ $? -eq 0 ]; then
    echo "✅ Recent affiliates query successful"
    echo "📋 Response:"
    cat "$OUTPUT_FILE" | jq .
    echo ""
else
    echo "❌ Recent affiliates query failed"
fi

# Test 4: Count by region filter
echo "🎯 Test 4: Count affiliates by region filter..."
aws lambda invoke \
    --function-name "$FUNCTION_NAME" \
    --payload '{"query_type":"count","region_filter":"US-WEST"}' \
    "$OUTPUT_FILE" 2>/dev/null

if [ $? -eq 0 ]; then
    echo "✅ Regional count filter successful"
    echo "📋 Response:"
    cat "$OUTPUT_FILE" | jq .
    echo ""
else
    echo "❌ Regional count filter failed"
fi

# Cleanup
rm -f "$OUTPUT_FILE"

echo "🏁 Lambda testing completed!"
echo ""
echo "💡 Tips:"
echo "   - Check CloudWatch logs: aws logs tail /aws/lambda/hermes-chimera-db-access --follow"
echo "   - Monitor function metrics in AWS Console"
echo "   - Use different query types and filters to test functionality"
