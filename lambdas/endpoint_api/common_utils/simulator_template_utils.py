import random
from string import Formatter
from typing import Any


def get_random_default_name(
    DEFAULT_NAMES: dict,
    language: str = "en",
    gender: str = None,
) -> str:
    """
    Return a random default name based on the specified language.
    If the language is not found or the list is empty, fall back to English.
    """
    names_for_lang = DEFAULT_NAMES.get(language)
    if not names_for_lang:
        names_for_lang = DEFAULT_NAMES.get("en", [])
    if not names_for_lang:
        return "DefaultName"
    return random.choice(names_for_lang)


def _get_subseed_description_(
    scenario_config: dict[str, str],
    subseed_name: str,
    SUBSEED_VALUES: dict[str, Any],
    language: str,
) -> str:
    if subseed_name not in scenario_config:
        raise Exception(f"{subseed_name} not in scenario config")

    subseed_value = scenario_config[subseed_name]
    subseed_dict = SUBSEED_VALUES.get(subseed_value, {})

    descriptions_dict = subseed_dict.get("description", {})

    # Fallback to English or empty
    descriptions_list = descriptions_dict.get(language, descriptions_dict.get("en", []))
    subseed_descrip = random.choice(descriptions_list) if descriptions_list else ""

    # Nested placeholders (e.g. {plan_details}, {injury_method})
    format_opts = [
        fn for _, fn, _, _ in Formatter().parse(subseed_descrip) if fn is not None
    ]
    format_values = {}
    for opt_name in format_opts:
        nested_dict = subseed_dict.get(opt_name, {})
        opt_list = nested_dict.get(language, nested_dict.get("en", []))
        format_values[opt_name] = random.choice(opt_list) if opt_list else ""

    return subseed_descrip.format(**format_values)
