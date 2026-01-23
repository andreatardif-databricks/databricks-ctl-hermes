def parse_app_request(app_request: dict) -> tuple:
    """Parse the APP request and convert it to model_input format, returning model_input, prompt, and conversation_id.
        
    Args:
        app_request (dict): The payload coming from the frontend

    Returns:
        model_input (dict): Cleaned and parsed app request to generate model input.
        prompt (str): Conversation transcript as string.
        conversation_id (str): Conversation id.
    """
    inputs = app_request.get("inputs", {})

    # Extract fields
    conversation_id = inputs.get("conversation_id", [""])[0]
    ip_address = inputs.get("ip_address", [""])[0]
    prompt = inputs.get("prompt", [""])[0]
    summary_type = inputs.get("summary_type", ["transfer_basic"])[0]
    language = inputs.get("language", ["en"])[0]
    temperature = float(inputs.get("temperature", ["0.0001"])[0])
    max_tokens = int(inputs.get("max_tokens", ["256"])[0])
    texter_name = inputs.get("texter_name", [None])[0]

    # Build the model_input dictionary without messages
    model_input = {
        "summary_type": summary_type,
        "language": language,
        "texter_name": texter_name,
        "messages": [],
        "max_tokens": max_tokens,
        "temperature": temperature
    }

    # Return model_input, prompt, and conversation_id
    return model_input, prompt, conversation_id
