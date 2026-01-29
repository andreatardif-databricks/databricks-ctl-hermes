import random
import re
from collections import Counter

from bl_training_final_assessment.response_generation import generate_sim
from common_utils.simulator_response_utils import (
    apply_guardrails,
    parse_model_response,
    truncate_response,
)


def process_model_response(
    completion: dict, model_input: dict, endpoint_url: str, endpoint_bearer_token: str
) -> str:
    """
    Process the raw model response, including parsing, applying guardrails,
    truncation, and splitting the response into multiple messages if necessary.

    Args:
        completion (dict): Raw response from the LLM.
        model_input (dict): The model input containing the conversation history.
        endpoint_url (str): The URL of the endpoint.
        endpoint_bearer_token (str): The authentication token for endpoint.

    Returns:
        str: Final processed response ready for the APP.
    """
    # Step 1: Parse the raw response to extract the assistant's message
    assistant_message = parse_model_response(completion, capitalize=True)

    # Step 2: Apply guardrails (handle possible AI responses)
    guardrail_message = apply_guardrails(
        model_input, assistant_message, endpoint_url, endpoint_bearer_token, capitalize=True
    )

    # Step 3: Apply response truncation
    final_response = truncate_response(guardrail_message)

    return final_response
