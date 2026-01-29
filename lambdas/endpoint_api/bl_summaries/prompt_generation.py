from bl_summaries.config import (
    LANG_MAP,
    SUMMARY_EXAMPLES,
    SUMMARY_GUIDELINES_EN,
    SUMMARY_INSTRUCTIONS_TRANSFERS_EN,
    SYSTEM_PROMPTS,
    USER_PROMPTS,
)


def initialize_summary_instruction(
    model_input: dict, conversation_id: str, SUMMARY_PROMPTS: dict = SYSTEM_PROMPTS
) -> dict:
    """Initialize the summarization instruction.

    Args:
        model_input (dict): Cleaned and parsed app request to generate model input.
        conversation_id (str): Conversation id.
        SUMMARY_PROMPTS (dict): Dictionary of different prompts.

    Returns:
        model_input (dict): Model input with summary instruction added.
    """
    # Retrieve specifics from model input
    messages = model_input.get("messages", [])
    language = model_input.get("language", [])
    summary_type = model_input.get("summary_type", "transfer_basic")

    # get summary instructions
    system_message_content = SUMMARY_PROMPTS.get(f"{summary_type}")
    system_message_content = system_message_content.format(**LANG_MAP[language])

    # Insert the system message at the beginning
    system_message = {"role": "system", "content": system_message_content}
    messages.insert(0, system_message)

    # update message value in model input
    model_input["messages"] = messages

    return model_input


def format_user_responses(
    model_input: dict, transcript: str, summary: str = None, USER_PROMPTS: dict = USER_PROMPTS
):
    # Retrieve specifics from model input
    messages = model_input.get("messages", [])
    language = model_input.get("language", "en")
    summary_type = model_input.get("summary_type", "transfer_basic")
    transcript = transcript.replace("\nhelper:", "\nresponder:").replace("’", "'")
    transcript = transcript.replace("\ntexter:", "\n\ntexter:").replace(
        "\nresponder:", "\n\nresponder:"
    )

    user_inst = USER_PROMPTS.get(f"{summary_type}")
    # Create convo transcript to summarize and insert as system message
    user_inst = user_inst.format(**LANG_MAP[language])

    if summary is None:  # latest summary
        messages.insert(
            len(messages) + 1,
            {
                "role": "user",
                "content": f"""{user_inst}\n\n### Conversation Transcript ###:\n{transcript}""",
            },
        )

    else:
        messages.insert(
            len(messages) + 1,
            {
                "role": "user",
                "content": f"""{user_inst}\n\n### Conversation Transcript ###:\n{transcript}""",
            },
        )
        messages.insert(len(messages) + 1, {"role": "assistant", "content": summary})

    return messages


def add_examples(
    model_input: dict,
    conversation_id: str,
    summary_examples: dict,
    USER_PROMPTS: dict = USER_PROMPTS,
) -> dict:
    """Add fix for model toxicity guardrail.

    Args:
        model_input (dict): Cleaned and parsed app request to generate model input.
        conversation_id (str): Conversation id.
        examples (dict): Dictionary of summary examples.

    Returns:
        model_input (dict): Model input with examples added.
    """

    language = model_input.get("language", "en")

    # insert examples as user/assistant messages
    for key, value in summary_examples[language].items():
        messages = format_user_responses(
            model_input,
            transcript=value["transcript"],
            summary=value["summary"],
            USER_PROMPTS=USER_PROMPTS,
        )

    # update message value in model input
    model_input["messages"] = messages

    return model_input


def add_conversation_transcript(
    model_input: dict, conversation_id: str, prompt: str, USER_PROMPTS: dict = USER_PROMPTS
) -> dict:
    """Add conversation transcript.

    Args:
        model_input (dict): Cleaned and parsed app request to generate model input.
        conversation_id (str): Conversation id.
        prompt (str): Conversation transcript as string.

    Returns:
        model_input (dict): Model input with conversation transcript added.
    """
    messages = format_user_responses(
        model_input, transcript=prompt, summary=None, USER_PROMPTS=USER_PROMPTS
    )

    # update message value in model input
    model_input["messages"] = messages

    return model_input


def consolidate_messages2generation(
    model_input: dict,
    prompt: str,
    conversation_id: str,
    SYSTEM_PROMPTS=SYSTEM_PROMPTS,
    USER_PROMPTS=USER_PROMPTS,
    SUMMARY_EXAMPLES=SUMMARY_EXAMPLES,
):

    # Initialize the summary instruction (adds the system message)
    model_input = initialize_summary_instruction(model_input, conversation_id, SYSTEM_PROMPTS)

    # Append the examples of conversations with suicidal ideation as user/assistant message pairs
    model_input = add_examples(model_input, conversation_id, SUMMARY_EXAMPLES, USER_PROMPTS)

    # Append the conversation transcript as user message
    model_input = add_conversation_transcript(model_input, conversation_id, prompt, USER_PROMPTS)

    return model_input
