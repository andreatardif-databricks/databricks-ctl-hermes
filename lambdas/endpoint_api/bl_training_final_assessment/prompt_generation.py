import random
from string import Formatter
from typing import Any, Dict, Union

from bl_training_final_assessment.config import (
    DEFAULT_NAMES,
    PRONOUNS_BY_LANGUAGE,
    SEED,
    SUBSEEDS,
    SUPPORTED_LANGUAGES,
    TEMPLATE,
)
from common_utils.simulator_template_utils import _get_subseed_description_, get_random_default_name

LANGUAGE_LABEL = {"en": "English", "es": "Spanish"}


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

    placeholder_names = [fn for _, fn, _, _ in Formatter().parse(seed_text) if fn]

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
        texter_name = get_random_default_name(DEFAULT_NAMES, language=language)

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
    cleaned = "\n".join(line.strip() for line in full_prompt.splitlines() if line.strip())
    return cleaned
