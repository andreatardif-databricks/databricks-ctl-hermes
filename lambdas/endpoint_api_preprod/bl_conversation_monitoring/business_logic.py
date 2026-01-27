from bl_conversation_monitoring.input_processing import parse_app_request
from bl_conversation_monitoring.proxy_generation import calculate_indicators


def process_app_request(app_request: dict, endpoint_url: str, endpoint_bearer_token: str) -> dict:
    """Process the app request and return the response in the required format."""

    ############################# Input Processing ###################################

    # Parse the app request into model_input and extract the messages
    model_input = parse_app_request(app_request)

    # Calculate Quality Indicators
    qi = calculate_indicators(model_input)

    # Format the response for the APP
    response = [{
        "0": {
            "conversation_id": model_input.get("conversation_id", ""),
            "quality_indicators": qi
        }
    }]
    return response
