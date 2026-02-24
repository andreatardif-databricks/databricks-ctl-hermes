import re

import pandas as pd

from bl_conversation_monitoring.config import CHAR_VARIANTS


def canonical_to_regex(phrase: str) -> str:
    """
    Replace canonical characters in phrase with regex classes for variants.

    This function converts a phrase with standard characters into a regex pattern
    that matches various unicode representations (e.g., curly quotes, em-dashes).

    Args:
        phrase: Input phrase with canonical characters

    Returns:
        Regex pattern string that matches character variants

    Example:
        >>> canonical_to_regex("I'm feeling...")
        "I['']m feeling(…|\\.{3})"
    """
    # Replace ellipsis first to avoid partial replacement
    phrase = phrase.replace("...", CHAR_VARIANTS["..."])
    for char, regex_class in CHAR_VARIANTS.items():
        if char != "...":
            phrase = phrase.replace(char, regex_class)
    return phrase


def has_phrases_general(message: str, list_phrases: list[str]) -> bool:
    """
    Check if any phrases from a list match in a message (case-insensitive).

    Converts phrases to handle character variants (quotes, dashes, ellipses)
    before pattern matching.

    Args:
        message: Text message to search
        list_phrases: List of regex phrase patterns to search for

    Returns:
        True if any phrase pattern found, False otherwise

    Example:
        >>> has_phrases_general("It sounds like you're upset", TENTAFIERS_PHRASES)
        True
    """
    # Convert all phrases to regex with variants
    list_phrases = [canonical_to_regex(phrase) for phrase in list_phrases]
    # Compile regex pattern for all phrases (case-insensitive)
    pattern = re.compile(
        r"|".join(list_phrases),
        re.IGNORECASE,
    )
    findings = pattern.findall(message)
    return len(findings) > 0


def search_all_tags(
    messages: pd.DataFrame, tags2filter: list[str] = None
) -> pd.DataFrame:
    """
    Find all messages that contain any of the specified tags.

    Args:
        messages: DataFrame with a 'tags' column containing lists of tag strings
        tags2filter: List of tag strings to search for (default: ["IRA_Thoughts"])

    Returns:
        Filtered DataFrame containing only messages with matching tags

    Example:
        >>> risk_messages = search_all_tags(messages, ["IRA_Thoughts", "IRA_SelfHarm"])
    """
    if tags2filter is None:
        tags2filter = ["IRA_Thoughts"]
    return messages[messages.tags.apply(lambda x: bool(set(tags2filter) & set(x)))]


def search_n_tag(
    messages: pd.DataFrame, tags2filter: list[str] = None, n: int = 0
) -> int:
    """
    Get the message number of the nth occurrence of specified tags.

    Args:
        messages: DataFrame with 'tags' columns
        tags2filter: List of tag strings to search for (default: ["IRA_Thoughts"])
        n: Index of occurrence to return (0-based, default: 0 for first)
            Use -1 for last occurrence

    Returns:
        Message number (int) of the nth occurrence, or -1 if not found

    Example:
        >>> first_thought_msg = search_n_tag(messages, ["IRA_Thoughts"], n=0)
        >>> last_safety_msg = search_n_tag(messages, ["SA_Desire"], n=-1)
    """
    if tags2filter is None:
        tags2filter = ["IRA_Thoughts"]
    filtered = search_all_tags(messages, tags2filter)
    if len(filtered) == 0:
        return -1
    return filtered.iloc[n].name  # index of row account for 0 indexing


def clean_text(
    text,
    remove_underscore=True,
    remove_new_lines=True,
    remove_scrubbed=True,
    remove_punctuation=True,
    lowercase=True,
    remove_doblespace=True,
    filler=" ",
    replacement="",
    **kwargs,
):
    if remove_underscore:
        double_underscore_re = r"(__)"
        text = re.sub(double_underscore_re, "_", text)
        text = text.replace("_", filler)
    if remove_new_lines:
        text = text.replace("\n", filler)
    if remove_scrubbed:
        text = text.replace("emoji", " emoji ")
        text = text.replace("[scrubbed]", replacement)
        text = text.replace("\bScrubbed\b", replacement)
        text = text.replace("\bscrubbed\b", replacement)
    if lowercase:
        text = str(text).lower()
    if remove_punctuation:
        punctuation_re = r"[^\w\s_]"
        text = re.sub(punctuation_re, "", text)
    if remove_doblespace:
        text = re.sub(" +", " ", text)
    return text
