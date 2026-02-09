def parse_app_request(app_request: dict) -> tuple:
    """Parse the APP request and convert it to model_input format, returning model_input, prompt, and conversation_id.
        
    Args:
        app_request (dict): The payload coming from the frontend

    Returns:
        model_input (dict): Cleaned and parsed app request to generate model input.
        prompt (str): Conversation transcript as string.
        conversation_id (str): Conversation id.
    """
    # Extract fields
    conversation_id = app_request.get("conversation_id", "")
    messages = app_request.get("messages", [])
    transcript = "\n".join([x["role"] + ": " + x['message'] for x in messages])
    ip_address = app_request.get("ip_address", "")
    summary_type = app_request.get("summary_type", "transfer_basic")
    language = app_request.get("language", "en")
    temperature = 0
    max_tokens = 512
    summary_params = app_request.get("summary_params", {"current_convo_phase": None})
    texter_name = app_request.get("texter_name", None)

    # Build the model_input dictionary without messages
    model_input = {
        "summary_type": summary_type,
        "language": language,
        "texter_name": texter_name,
        "messages": [],
        "max_tokens": max_tokens,
        "temperature": temperature,
        "summary_params": summary_params,
    }

    # Return model_input, transcript, and conversation_id
    return model_input, transcript, conversation_id
