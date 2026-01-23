import random
from string import Formatter
from typing import Dict, Any, Union
from bl_training_final_assessment.config import DEFAULT_NAMES, TEMPLATE, SEED, SUBSEEDS, SUPPORTED_LANGUAGES, PRONOUNS_BY_LANGUAGE
LANGUAGE_LABEL = {"en": "English", "es": "Spanish"}


def get_random_default_name(language: str = "en", gender: str = None) -> str:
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
    scenario_config: Dict[str, str],
    subseed_name: str,
    SUBSEED_VALUES: Dict[str, Any],
    language: str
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
    format_opts = [fn for _, fn, _, _ in Formatter().parse(subseed_descrip) if fn is not None]
    format_values = {}
    for opt_name in format_opts:
        nested_dict = subseed_dict.get(opt_name, {})
        opt_list = nested_dict.get(language, nested_dict.get("en", []))
        format_values[opt_name] = random.choice(opt_list) if opt_list else ""

    return subseed_descrip.format(**format_values)


def get_seed_description(
    scenario_config: Dict[str, Any],
    texter_name: str,
    SUBSEEDS: Dict[str, Any],
    SEED: str,
    language: str = "en",
) -> str:
    """
    Fill the English SEED with language-aware subseeds plus
    {language_name}, {texter_name}, {pronouns}.
    """
    seed_text = SEED

    placeholder_names = [
        fn for _, fn, _, _ in Formatter().parse(seed_text) if fn
    ]

    filled: Dict[str, str] = {}
    for name in placeholder_names:
        if name == "texter_name":
            filled[name] = texter_name
        elif name == "pronouns":
            filled[name] = PRONOUNS_BY_LANGUAGE.get(language, "they/them")
        elif name == "language_name":
            filled[name] = LANGUAGE_LABEL[language]
        else:
            base = name[:-5] if name.endswith("_desc") else name
            filled[name] = _get_subseed_description_(
                scenario_config,
                base,
                SUBSEEDS.get(base, {}),
                language,
            )

    return seed_text.format(**filled)


def get_template(
    language: str = "en",
    texter_name: str = None,
    SEED: Union[str, Dict[str, str]] = SEED,
    **kwargs,
) -> str:
    """
    Build the full system prompt.

    • The base prompt (`SEED`) is always English.
    • The final line “write all your answers EXCLUSIVELY in <language>”
      is inserted via TEMPLATE["BASE"].
    • Language-specific sub-seed values (crisis, coping_pref, etc.) are still
      looked up in their 'en'/'es' dictionaries.
    """

    # Pick default name if caller didn’t supply one
    if not texter_name:
        texter_name = random.choice(DEFAULT_NAMES.get(language, DEFAULT_NAMES["en"]))

    # scenario-specific seed block
    scenario_config = kwargs.copy()
    scenario_seed = get_seed_description(
        scenario_config=scenario_config,
        texter_name=texter_name,
        SUBSEEDS=SUBSEEDS,
        SEED=SEED,
        language=language,
    )

    # fill base template
    language_selected = LANGUAGE_LABEL[language]

    full_prompt = TEMPLATE["BASE"]["description"].format(
        current_seed=scenario_seed,
        language_selected=language_selected,
    )

    # clean extra whitespace
    cleaned = "\n".join(
        line.strip() for line in full_prompt.splitlines() if line.strip()
    )
    return cleaned
