from typing import Dict, List, Tuple

VERSION = "v0.0.1"
MESSAGE_THRESHOLD_IRA: int = 8 - 1  # account for 0 indexing

STANDARD_THOUGHTS_QUESTION: str = (
    r"have (?:you )?had any thoughts (?:of|about) suicide in the (?:last|past) few days, including today\?"
)

STANDARD_SELFHARM_QUESTION: str = r"have you taken any action to harm yourself today\?"

# Mapping of canonical characters to regex classes for common variants
# This ensures patterns match regardless of unicode character variations
CHAR_VARIANTS: Dict[str, str] = {
    "'": r"['’]",  # straight and curly apostrophe
    '"': r'["”]',  # straight and curly double quotes
    "-": r"[-–—]",  # hyphen, en dash, em dash
    "...": r"(…|\.{3})",  # ellipsis: unicode or three dots
}
