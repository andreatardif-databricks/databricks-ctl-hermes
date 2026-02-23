import re

from bl_summaries.config import CURRENT_PHASE_MAPPING


def postprocess_text(
    text: str,
    # name: str = "",
    human_prefix: str = "user:",
    assistant_prefix: str = "assistant:",
    strip_name: bool = True,
    **kwargs,
) -> str:
    """Eliminates whispers, reactions, ellipses, and quotation marks from generated text by LLMs.

    Args:
        text (str): The text to process.
        name (str, optional): Name to strip from the beginning of the text. Defaults to "".
        human_prefix (str, optional): The user prefix to remove. Defaults to "user:".
        assistant_prefix (str, optional): The assistant prefix to remove. Defaults to "assistant:".
        strip_name (bool, optional): Whether to remove the name at the beginning of the text. Defaults to True.

    Returns:
        str: Cleaned text.
    """
    if text:
        # Replace ellipses with a single period
        text = re.sub(r"\.\.\.", ".", text)

        # Remove unnecessary role prefixes
        text = text.replace(human_prefix, "").replace(assistant_prefix, "")

        # Remove whispers or other marked reactions
        whispers = re.compile(r"(\([\w\s]+\))")  # remove things like "(whispers)"
        reactions = re.compile(r"(\*[\w\s]+\*)")  # remove things like "*stutters*"
        text = whispers.sub("", text)
        text = reactions.sub("", text)

        # Remove double quotation marks
        text = text.replace('"', "")

        # Remove stutters of any length (e.g., "M-m-my" or "M-m-m-m-my" or "M-My" to "My")
        text = re.sub(r"\b(\w)(-\1)+-\1(\w*)", r"\1\3", text, flags=re.IGNORECASE)

        # Normalize spaces
        text = re.sub(r"\s+", " ", text).strip()

    return text


def extract_summary(
    response: str, pattern: str = "# Step 4: Summary:", **kwargs
) -> str:
    splits_ = response.split(pattern)
    if len(splits_) != 2:
        return response
    return splits_[1].strip()


def parse_model_response(response: str, model_input: dict, **kwargs) -> str:
    """
    Parse the LLM response to extract the assistant's message and apply initial post-processing.

    Args:
        response (str): The raw response from the LLM as string.
        name (str, optional): Name to strip from the beginning of the text. Defaults to "".

    Returns:
        str: The cleaned and parsed summary.
    """

    # response = extract_summary(response, **kwargs)

    language = model_input.get("language", "en")
    current_convo_phase = model_input.get("summary_params", {}).get(
        "current_convo_phase", None
    )

    cleaned_text = postprocess_text(
        response, human_prefix="user:", assistant_prefix="assistant:", **kwargs
    )

    curr_phase_suffix = CURRENT_PHASE_MAPPING.get(current_convo_phase, "")
    curr_phase_suffix = (
        curr_phase_suffix.get(language, "")
        if isinstance(curr_phase_suffix, dict)
        else ""
    )
    if curr_phase_suffix != "":
        cleaned_text += " " + curr_phase_suffix

    return cleaned_text
