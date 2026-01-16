import random
from string import Formatter
from typing import Dict, Any, Union
from bl_texter_simulator.config import DEFAULT_NAMES, TEMPLATE, SEED, SUBSEEDS, SUPPORTED_LANGUAGES, COPING_PREFERENCES


_LANGUAGE_NAMES = {
    "en": "English",
    "es": "Spanish",
}
_PRONOUNS = {
    "en": "they/them",
    "es": "elle/le",
}

def get_random_default_name(language: str = "en", gender: str = None) -> str:
    names_for_lang = DEFAULT_NAMES.get(language) or DEFAULT_NAMES.get("en", [])
    return random.choice(names_for_lang) if names_for_lang else "DefaultName"

def _choose_random_coping_key(exclude_default: bool = True) -> str:
    keys = list(COPING_PREFERENCES.keys())
    if exclude_default and "default" in keys:
        keys.remove("default")
    # Fallback safety
    if not keys:
        return "default"
    return random.choice(keys)

def _get_subseed_description_(
    scenario_config: Dict[str, str],
    subseed_name: str,
    SUBSEED_VALUES: Dict[str, Any],
    language: str
) -> str:
    if subseed_name not in scenario_config:
        # Empty if not configured
        return ""

    subseed_value = scenario_config[subseed_name]
    subseed_dict = SUBSEED_VALUES.get(subseed_value, {})
    descriptions_dict = subseed_dict.get("description", {})

    # Fallback chain: target language -> English -> empty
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
    SUBSEEDS_MAP: Dict[str, Any],
    SEED_SPEC: Union[str, Dict[str, str]],
    language: str = "en"
) -> str:
    # 1) Pick seed text
    seed_text = SEED_SPEC.get(language, SEED_SPEC.get("en", "")) if isinstance(SEED_SPEC, dict) else SEED_SPEC

    # 2) Find placeholders in the seed
    placeholders = [fn for _, fn, _, _ in Formatter().parse(seed_text) if fn is not None]

    # 3) Build substitution dict
    subs = {}
    for name in placeholders:
        if name == "texter_name":
            subs[name] = texter_name
        elif name == "language_name":
            subs[name] = _LANGUAGE_NAMES.get(language, language)
        elif name == "pronouns":
            subs[name] = _PRONOUNS.get(language, _PRONOUNS.get("en", "they/them"))
        else:
            # Map names like "crisis", "coping_preference", "suicidal_thoughts", etc.
            base_name = name[:-5] if name.endswith("_desc") else name
            subseed_dict = SUBSEEDS_MAP.get(base_name)
            if subseed_dict is None:
                # Unknown placeholder: make it empty instead of raising
                subs[name] = ""
            else:
                subs[name] = _get_subseed_description_(
                    scenario_config, base_name, subseed_dict, language
                )
    return seed_text.format(**subs)

def get_template(
    language: str = "en",
    texter_name: str = None,
    SEED: Union[str, Dict[str, str]] = SEED,
    **kwargs
) -> str:
    """
    Generate the conversation template matching config.py's TEMPLATE structure.
    Also randomizes coping_preference (excluding 'default') across scenarios.
    """
    template = TEMPLATE.get("BASE", {}).get("description", "")
    if not template:
        raise ValueError("Template for 'BASE' not found in TEMPLATE.")

    # Name fallback
    if not texter_name:
        texter_name = get_random_default_name(language=language)

    # Scenario config (copy so we can edit safely)
    scenario_config = kwargs.copy()

    # Always randomize coping_preference (excluding 'default')
    scenario_config["coping_preference"] = _choose_random_coping_key(exclude_default=True)

    # Build the seed with subseeds and scenario
    scenario_seed = get_seed_description(
        scenario_config=scenario_config,
        texter_name=texter_name,
        SUBSEEDS_MAP=SUBSEEDS,
        SEED_SPEC=SEED,
        language=language
    )

    # Fill template
    formatted = template.format(current_seed=scenario_seed)

    # Tidy whitespace
    return "\n".join(line.strip() for line in formatted.split("\n") if line.strip())
