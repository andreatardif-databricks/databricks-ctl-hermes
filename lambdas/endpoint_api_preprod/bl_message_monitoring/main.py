import logging
import os
import boto3
import json
from bl_message_monitoring.business_logic import process_app_request
logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

def function_handler(*, event, workspace, aws_region):
    logger.info(f"Workspace: {workspace}")
    logger.info(f"AWS Region: {aws_region}")
    
    session = boto3.session.Session(region_name=aws_region)
    ssm_client = session.client('ssm')

    # Retrieve parameters from SSM
    endpoint_url = ssm_client.get_parameter(
        Name=f"/databricks/{workspace}/serving-endpoint/message_monitoring_llm/endpoint_url"
    )["Parameter"]["Value"]

    bearer_token_arn = ssm_client.get_parameter(
        Name=f"/databricks/{workspace}/serving-endpoint/message_monitoring_llm/endpoint_bearer_token_arn"
    )["Parameter"]["Value"]

    # Retrieve the bearer token from Secrets Manager
    asm_client = session.client('secretsmanager')
    endpoint_bearer_token = asm_client.get_secret_value(
        SecretId=bearer_token_arn
    )['SecretString']

    # Parse the request body
    if 'body' not in event:
        return {
            "statusCode": 400,
            "headers": {
                "Content-Type": "application/json"
            },
            "body": "Request body is missing"
        }

    try:
        app_request = json.loads(event['body'])
    except json.JSONDecodeError:
        return {
            "statusCode": 400,
            "headers": {
                "Content-Type": "application/json"
            },
            "body": "Invalid JSON in request body"
        }

    # Process the APP request using BL functions
    try:
        response = process_app_request(app_request, endpoint_url, endpoint_bearer_token)
    except Exception as e:
        logger.exception("Error processing APP request")
        return {
            "statusCode": 500,
            "headers": {
                "Content-Type": "application/json"
            },
            "body": json.dumps({"error": str(e)})
        }

    # Return the response
    return {
        "statusCode": 200,
        "headers": {
            "Content-Type": "application/json"
        },
        "body": json.dumps(response)
    }
