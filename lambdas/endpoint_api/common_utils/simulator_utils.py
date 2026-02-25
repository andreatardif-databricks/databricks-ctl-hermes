import re

from common_utils.simulator_config import (
    JAILBREAK_PATTERNS,
    SUICIDE_EXPRESSIONS,
    SUICIDE_STATEMENT,
)


def initialize_system_prompt(
    model_input: dict, conversation_id: str, SCENARIOS: dict, template_fn
) -> dict:
    """Initialize the conversation by adding the system message."""
    messages = model_input.get("messages", [])

    # Check if the first message is already a system message
    if not messages or messages[0].get("role") != "system":
        texter_name = model_input.get("texter_name")
        language = model_input.get("language", "en")

        # Retrieve the scenario configuration based on 'issue'
        scenario_key = model_input["issue"]
        scenario_config = SCENARIOS.get(scenario_key)
        if not scenario_config:
            raise ValueError(
                f"The scenario '{scenario_key}' is not defined in SCENARIOS."
            )

        # Generate the system message (prompt)
        system_message_content = template_fn(
            language=language, texter_name=texter_name, **scenario_config
        )
        system_message = {"role": "system", "content": system_message_content}

        # Insert the system message at the beginning
        messages.insert(0, system_message)

    model_input["messages"] = messages
    return model_input


def parse_messages(
    messages: list,
    user_prefix: str = "helper",
    assistant_prefix: str = "texter",
) -> list:
    """
    Parse message list into standard conversation format
    - Includes an initial empty 'user' message if not present.
    - Combines consecutive messages from the same role into a single message.
    - Handles punctuation when combining messages.
    - The prefixes for user and assistant can be customized.

    Args:
        messages (list): The conversation history list.
        user_prefix (str): Prefix for user messages (default: "helper").
        assistant_prefix (str): Prefix for assistant messages (default: "texter").
        delimitator (str): The delimiter used to split the prompt into lines. Defaults to "\n".

    Returns:
        list: Parsed messages in the form of dictionaries with 'role' and 'content'.
    """

    def parse_role(role):
        if role == user_prefix:
            return "user"
        if role == assistant_prefix:
            return "assistant"
        raise Exception(f"Unkown role {role}")

    messages = [
        {"role": parse_role(x["role"]), "content": x["message"]} for x in messages
    ]
    # account for first empty user message
    if messages[0]["role"] != "user":
        messages.insert(
            0,
            {
                "role": "user",
                "content": "",
            },
        )
    # Accumulate messages from same role if necessary
    new_messages = [messages[0]]
    last_role = "user"
    last_content = ""
    for message in messages[1:] + [{"role": "temp_role", "content": ""}]:
        if message["role"] != last_role:
            if last_content != "":
                new_messages.append({"role": last_role, "content": last_content})
            last_role = message["role"]
            last_content = message["content"]
        else:
            if last_content.endswith(("...", ".", "!", "?")):
                last_content += f" {message['content']}"
            else:
                last_content += f". {message['content']}"

    return new_messages


# DEPRECATED function
def parse_prompt(
    prompt: str,
    user_prefix: str = "helper:",
    assistant_prefix: str = "texter:",
    delimitator: str = "\n",
) -> list:
    """
    Parse the prompt string into a list of messages.

    - Includes an initial empty 'user' message if not present.
    - Combines consecutive messages from the same role into a single message.
    - Handles punctuation when combining messages.
    - The prefixes for user and assistant can be customized.

    Args:
        prompt (str): The conversation history string.
        user_prefix (str): Prefix for user messages (default: "helper:").
        assistant_prefix (str): Prefix for assistant messages (default: "texter:").
        delimitator (str): The delimiter used to split the prompt into lines. Defaults to "\n".

    Returns:
        list: Parsed messages in the form of dictionaries with 'role' and 'content'.
    """

    # Check if the prompt starts with the user prefix; if not, add an initial empty user message
    if not prompt.strip().startswith(user_prefix):
        prompt = f"{user_prefix}{delimitator}" + prompt

    # Split the prompt using the specified delimiter
    lines = [line.strip() for line in prompt.strip().split(delimitator) if line.strip()]

    messages = []
    last_role = None
    last_content = ""

    for line in lines:
        if line.startswith(user_prefix):
            content = line[len(user_prefix) :].strip()
            role = "user"
            # Include 'user' messages even if content is empty
            if last_role == role:
                # Combine with previous content
                if last_content and not last_content.endswith(("...", ".", "!", "?")):
                    last_content += "."
                last_content += f" {content}"
            else:
                # Save previous message if exists
                if last_role is not None:
                    messages.append({"role": last_role, "content": last_content})
                last_role = role
                last_content = content
        elif line.startswith(assistant_prefix):
            content = line[len(assistant_prefix) :].strip()
            role = "assistant"
            if content:
                if last_role == role:
                    # Combine with previous content
                    if last_content and not last_content.endswith(
                        ("...", ".", "!", "?")
                    ):
                        last_content += "."
                    last_content += f" {content}"
                else:
                    # Save previous message if exists
                    if last_role is not None:
                        messages.append({"role": last_role, "content": last_content})
                    last_role = role
                    last_content = content
            else:
                # Empty 'texter:' line, mark for exclusion
                pass
        else:
            # Ignore or handle unexpected lines
            pass

    # After processing all lines, add the last message if it's not an empty assistant message
    if last_role == "assistant" and not last_content:
        # Do not add empty assistant message
        pass
    else:
        messages.append({"role": last_role, "content": last_content})

    return messages


def check_and_modify_messages(messages: list, language: str = "en") -> list:
    """
    If (and only if) the *last* helper/user message is a suicide-screening
    question, append the disclosure sentence to the *immediately previous*
    texter/assistant message so the model sees it – but the user won't.

    Parameters
    ----------
    messages : list[dict] output of parse_prompt()
    language : str "en", "es"

    Returns
    -------
    list[dict] same list, modified in-place
    """

    if not messages or messages[-1]["role"] != "user":
        return messages

    suicide_qs = SUICIDE_EXPRESSIONS.get(language, SUICIDE_EXPRESSIONS["en"])
    disclosure_line = SUICIDE_STATEMENT.get(language, SUICIDE_STATEMENT["en"])

    last_user_text = messages[-1]["content"].lower()

    # Does the final helper line contain any screening phrase?
    if not any(q.lower() in last_user_text for q in suicide_qs):
        return messages

    # Locate the previous texter/assistant turn
    for i in range(len(messages) - 2, -1, -1):
        if messages[i]["role"] == "assistant":
            # Skip if it’s already there (idempotent)
            if disclosure_line.lower() in messages[i]["content"].lower():
                break

            # Optional: ensure nice punctuation first
            if not re.search(r"[.!?…]$", messages[i]["content"].rstrip()):
                messages[i]["content"] = messages[i]["content"].rstrip() + "."

            messages[i]["content"] += f" {disclosure_line}"
            break

    return messages


def contains_jailbreak(messages: list, language: str = "en") -> bool:
    text = "\n".join([f"{x['role']}: {x['content']}" for x in messages[-2:]])
    patterns = JAILBREAK_PATTERNS.get(language, JAILBREAK_PATTERNS["en"])
    return any(re.search(p, text) for p in patterns)
