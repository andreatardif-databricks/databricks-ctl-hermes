def initialize_summary_instruction(model_input: dict, conversation_id: str, summary_prompts: dict) -> dict:
    """Initialize the summarization instruction.

    Args:
        model_input (dict): Cleaned and parsed app request to generate model input.
        conversation_id (str): Conversation id.
        summary_prompts (dict): Dictionary of different prompts.

    Returns:
        model_input (dict): Model input with summary instruction added.
    """
    # Retrieve specifics from model input 
    messages = model_input.get("messages", [])
    language = model_input.get("language", [])
    summary_type = model_input.get("summary_type", [])
    
    # select language transfer type 
    if language == "es":
        summary_type = summary_type + "_{}".format(language)
    else: 
        None

    # get summary instructions
    system_message_content = summary_prompts.get(summary_type)
    
    # Insert the system message at the beginning
    system_message = {"role": "system", "content": system_message_content}
    messages.insert(0, system_message)

    # update message value in model input
    model_input['messages'] = messages

    return model_input

def add_examples(model_input: dict, conversation_id: str, summary_examples: dict) -> dict:
    """Add fix for model toxicity guardrail.
    
    Args:
        model_input (dict): Cleaned and parsed app request to generate model input.
        conversation_id (str): Conversation id.
        examples (dict): Dictionary of summary examples.

    Returns:
        model_input (dict): Model input with examples added.
    """
    # Retrieve specifics from model input 
    messages = model_input.get("messages", [])
    language = model_input.get("language", [])

    # insert examples as user/assistant messages
    for key, value in summary_examples[language].items():
        messages.insert(len(messages)+1, {"role": "user", "content": value['transcript']})
        messages.insert(len(messages)+1, {"role": "assistant", "content": value["summary"]})

    # update message value in model input
    model_input['messages'] = messages

    return model_input
  
def add_conversation_transcript(model_input: dict, conversation_id: str, prompt: str) -> dict:
    """Add conversation transcript.
    
    Args:
        model_input (dict): Cleaned and parsed app request to generate model input.
        conversation_id (str): Conversation id.
        prompt (str): Conversation transcript as string.

    Returns:
        model_input (dict): Model input with conversation transcript added.  
    """
    # Retrieve specifics from model input
    messages = model_input.get("messages", [])

    # Create convo transcript to summarize and insert as user message
    conversation_transcript = {"role": "user", "content": """### Conversation Transcript ###:\n{}""".format(prompt)}
    messages.insert(len(messages)+1, conversation_transcript)

    # update message value in model input
    model_input['messages'] = messages

    return model_input
