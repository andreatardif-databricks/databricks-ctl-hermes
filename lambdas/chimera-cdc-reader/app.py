"""
Chimera CDC Reader Lambda Function
Reads Change Data Capture events from Chimera database
"""
import json
import logging

# Configure logging
logger = logging.getLogger()
logger.setLevel(logging.INFO)


def lambda_handler(event, context):
    """
    Lambda function handler
    
    Args:
        event: Event data passed to the function
        context: Runtime information
    
    Returns:
        dict: Response object
    """
    logger.info("Hello World from Chimera CDC Reader!")
    logger.info(f"Event: {json.dumps(event)}")
    logger.info(f"Function ARN: {context.invoked_function_arn}")
    logger.info(f"Request ID: {context.aws_request_id}")
    
    return {
        'statusCode': 200,
        'body': json.dumps({
            'message': 'Hello World from Chimera CDC Reader!',
            'function': context.function_name,
            'version': context.function_version,
            'request_id': context.aws_request_id
        })
    }
