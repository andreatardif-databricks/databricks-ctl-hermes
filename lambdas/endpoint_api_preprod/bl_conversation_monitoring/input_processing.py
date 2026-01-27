import pandas as pd
def parse_app_request(app_request: dict) -> dict:
    """Parse the APP request and convert it to model_input format, returning model_input, prompt, and conversation_id."""   
    # Extract fields
    conversation_id = app_request.get("conversation_id", "")
    
    messages = app_request.get("messages", [])
    messages = pd.DataFrame(messages)
    messages = pd.concat([
        messages,
        pd.json_normalize(messages["metadata"])
    ], axis=1)
    if "tags" in messages.columns:
        messages['tags'] = messages['tags'].apply(lambda v: [] if pd.isna(v) else v)
    else:
        messages["tags"] = messages.metadata.apply(lambda x: [])

    ip_address = app_request.get("ip_address", "")
    language = app_request.get("language", "en")

    # Build the model_input dictionary without messages
    model_input = {
        "conversation_id": conversation_id,
        "messages": messages,
        "language": language,
    }

    # Return model_input, prompt, and conversation_id
    return model_input
