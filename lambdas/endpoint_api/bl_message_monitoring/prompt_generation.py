from bl_message_monitoring.config import SUPPORTED_LANGUAGES, SYS_TEMPLATE, USER_TEMPLATE
from bl_message_monitoring.json_parser import parser
from bl_message_monitoring.truncation_utils import truncate_context


def consolidate_messages2generation(model_input: dict):

    # Initialize the summary instruction (adds the system message)
    model_input = initialize_messages_sys(model_input)

    # Append the examples of conversations with suicidal ideation as user/assistant message pairs
    model_input = add_user_message(model_input)

    return model_input


def initialize_messages_sys(model_input: dict) -> dict:
    """Initialize the conversation by adding the system message."""
    messages = model_input.get("messages", [])

    # Check if the first message is already a system message
    if not messages or messages[0].get("role") != "system":
        language = model_input.get("language", "en")
        if language not in SUPPORTED_LANGUAGES:
            raise Exception(
                f"Languange {language} is not supported, must be one of {SUPPORTED_LANGUAGES}"
            )
        # Generate the system message (prompt)
        system_message_content = get_template(
            parser=parser,
            language=language,
        )
        system_message = {"role": "system", "content": system_message_content}

        # Insert the system message at the beginning
        messages.insert(0, system_message)

    model_input["messages"] = messages

    return model_input


def get_template(parser, language: str = "en", SYS_TEMPLATE: str = SYS_TEMPLATE, **kwargs) -> str:
    """
    Generate the conversation template matching config.py's TEMPLATE.
    Includes json parser instructions in template
    """
    template = SYS_TEMPLATE.get(language, "")
    template = template.format(parser_instructions=parser.get_format_instructions())

    # Tidy whitespace
    return template.strip()


def add_user_message(
    model_input: dict, USER_TEMPLATE: str = USER_TEMPLATE, apply_trunc: bool = True
) -> dict:
    from bl_message_monitoring.tokenizer import Tokenizer

    tokenizer = Tokenizer.get_instance()
    messages = model_input.get("messages", [])
    previous_messages = model_input.get("previous_messages", "")
    current_message = model_input.get("current_message", "")
    language = model_input.get("language", "en")
    max_seq_length = model_input.get("max_input_tokens")

    user_msg = USER_TEMPLATE.get(language, "")
    if apply_trunc:
        previous_messages = truncate_context(
            previous_messages,
            [x["content"] for x in messages] + [user_msg],
            current_message,
            tokenizer,
            max_seq_length=max_seq_length,
            truncate_to_complete_messages=False,
        )

    user_msg = user_msg.format(context=previous_messages, message=current_message)
    user_msg = {"role": "user", "content": user_msg}
    messages.append(user_msg)
    model_input["messages"] = messages
    return model_input
