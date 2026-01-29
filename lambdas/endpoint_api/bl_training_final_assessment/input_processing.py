import re

from common_utils.simulator_utils import check_and_modify_messages, parse_messages


def parse_app_request(app_request: dict) -> tuple:
    """
    Parse the APP payload and return
      • model_input (dict with no messages yet)
      • prompt      (raw transcript string)
      • conversation_id
    """
    conversation_id = app_request.get("conversation_id", "")
    issue = app_request.get("scenario", "full_convo")
    language = app_request.get("language", "en")
    temperature = float(app_request.get("temperature", "0.7"))
    max_tokens = int(app_request.get("max_tokens", "128"))
    raw_name = app_request.get("texter_name", None)

    messages = app_request.get("messages", [])
    # parse messages to standard format
    messages = parse_messages(messages)
    # Pass language so the disclosure check uses the right lists
    messages = check_and_modify_messages(messages, language=language)

    model_input = {
        "issue": issue,
        "language": language,
        "texter_name": raw_name,
        "messages": messages,
        "max_tokens": max_tokens,
        "temperature": temperature,
    }

    return model_input, conversation_id
