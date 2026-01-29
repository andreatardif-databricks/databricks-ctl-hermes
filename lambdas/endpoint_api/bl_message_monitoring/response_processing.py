import logging

from bl_message_monitoring.config import DEFAULT_SUBP_DICT
from bl_message_monitoring.json_parser import parser

logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)


def process_model_response(completion: dict, model_input: dict) -> str:
    """
    Process the raw model response, including parsing.

    Args:
        completion (dict): Raw response from the LLM.
        model_input (dict): The model input containing the conversation history.

    Returns:
        str: Final processed response ready for the APP.
    """
    # Step 1: Parse the raw response to extract the assistant's message
    tags_dict = parse_model_response(completion)
    tags = [k for k, v in tags_dict.items() if v]
    return {
        "message_id": model_input.get("message_id", ""),
        "metadata": {
            "tags": tags,
        },
    }


def parse_model_response(
    response: str, parser=parser, DEFAULT_SUBP_DICT: dict = DEFAULT_SUBP_DICT
) -> str:
    """
    Parse the LLM response to extract the assistant's message and apply initial post-processing.

    Args:
        response (str): The raw response from the LLM.
        name (str, optional): Name to strip from the beginning of the text. Defaults to "".

    Returns:
        str: The cleaned and parsed assistant's message.
    """
    try:
        parsed_dict = parser.parse(response)
        return parsed_dict
    except Exception as e:
        logger.warning(f"Error: {e}")
        return DEFAULT_SUBP_DICT
