"""
KHP Webchat Export Lambda Function

Extracts 2025 webchat conversation data from MySQL, decrypts IP addresses,
and exports to CSV in KHP's S3 bucket.

Environment Variables:
    ENCRYPTION_SECRET_ARN: ARN of Secrets Manager secret containing encryption key
    DB_SECRET_ARN: ARN of Secrets Manager secret containing DB credentials
    DESTINATION_BUCKET: S3 bucket name for CSV export
    DESTINATION_PREFIX: S3 key prefix (e.g., 'ctl-exports/')
    LOG_LEVEL: Logging level (default: INFO)
"""

import json
import logging
import os
from typing import Dict, Any

# Configure logging
logger = logging.getLogger()
log_level = os.environ.get("LOG_LEVEL", "INFO")
logger.setLevel(getattr(logging, log_level))


def get_required_env(var_name: str) -> str:
    """Get required environment variable or raise error with clear message."""
    value = os.environ.get(var_name)
    if not value:
        raise ValueError(f"Required environment variable '{var_name}' is not set")
    return value


def lambda_handler(event: Dict[str, Any], context: Any) -> Dict[str, Any]:
    """
    Lambda handler for KHP webchat export.
    
    Args:
        event: Lambda event (currently unused, manual invocation only)
        context: Lambda context
        
    Returns:
        Response dict with status and message
    """
    logger.info("KHP Webchat Export Lambda started")
    logger.info(f"Event: {json.dumps(event)}")
    
    # TODO: Implement full export logic
    # For now, return hello world response
    
    response = {
        "statusCode": 200,
        "body": json.dumps({
            "message": "Hello World from KHP Webchat Export Lambda",
            "version": "1.0.0",
            "status": "success"
        })
    }
    
    logger.info("Lambda execution completed successfully")
    return response
