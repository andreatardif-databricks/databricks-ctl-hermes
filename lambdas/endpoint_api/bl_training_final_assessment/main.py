import json
import logging

from bl_training_final_assessment.business_logic import process_app_request

logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)


def function_handler(*, app_request, endpoint_url, endpoint_bearer_token):
    try:
        response = process_app_request(app_request, endpoint_url, endpoint_bearer_token)
    except Exception as e:
        logger.exception("Error processing APP request")
        return {
            "statusCode": 500,
            "headers": {"Content-Type": "application/json"},
            "body": json.dumps({"error": str(e)}),
        }

    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(response),
    }
