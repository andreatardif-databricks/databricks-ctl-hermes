def parse_app_request(app_request: dict) -> dict:
    """Parse the APP request and convert it to model_input format, returning model_input, prompt, and conversation_id."""
    
    inputs = app_request.get("inputs", {})
    
    # Extract fields
    conversation_id = inputs.get("conversation_id", "")
    message_id = inputs.get("message_id", "")
    previous_messages = inputs.get("previous_messages", "")
    current_message = inputs.get("current_message", "")
    language = inputs.get("language", "en")
    temperature = float(inputs.get("temperature", "0"))
    max_tokens = int(inputs.get("max_tokens", "100"))
    max_input_tokens = int(inputs.get("max_input_tokens", "1500"))

    # Build the model_input dictionary without messages
    model_input = {
        "conversation_id": conversation_id,
        "message_id": message_id,
        "previous_messages": previous_messages,
        "current_message": current_message,
        "language": language,
        "messages": [],
        "max_tokens": max_tokens,
        "max_input_tokens": max_input_tokens,
        "temperature": temperature
    }

    # Return model_input, prompt, and conversation_id
    return model_input
