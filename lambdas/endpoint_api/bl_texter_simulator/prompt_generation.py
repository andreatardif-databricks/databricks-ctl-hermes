import random
import unicodedata
from typing import Any

from bl_texter_simulator.config import DEFAULT_NAMES, SEED, TEMPLATE, TEXTER_CRISES
from common_utils.simulator_template_utils import get_random_default_name


_LANGUAGE_NAMES = {
    "en": "English",
    "es": "Spanish",
}


def _strip_accents(s: str) -> str:
    return "".join(
        ch for ch in unicodedata.normalize("NFKD", s) if not unicodedata.combining(ch)
    )


def _normalize_name(name: str) -> str:
    return _strip_accents(name).strip().lower()


def _all_default_names() -> list[str]:
    out: list[str] = []
    for _, names in DEFAULT_NAMES.items():
        out.extend(names)
    return out


def _canonicalize_name(name: str, language: str) -> str | None:
    """
    Try to map an arbitrary name string to one of DEFAULT_NAMES entries.
    Accent-insensitive (e.g., 'Maria' -> 'María').

    Priority:
      1) Names from DEFAULT_NAMES[language]
      2) Names from DEFAULT_NAMES['en'] (fallback list)
      3) Names from any language list
    """
    if not name or not str(name).strip():
        return None

    raw = str(name).strip()

    # 1) exact match in language list
    lang_list = DEFAULT_NAMES.get(language, [])
    if raw in lang_list:
        return raw

    # 2) exact match in English list
    en_list = DEFAULT_NAMES.get("en", [])
    if raw in en_list:
        return raw

    # normalized match helper
    target = _normalize_name(raw)

    # 1) normalized in language list
    for candidate in lang_list:
        if _normalize_name(candidate) == target:
            return candidate

    # 2) normalized in English list
    for candidate in en_list:
        if _normalize_name(candidate) == target:
            return candidate

    # 3) normalized across all names
    for candidate in _all_default_names():
        if _normalize_name(candidate) == target:
            return candidate

    return None


def _ensure_list(value: Any) -> list[str]:
    if value is None:
        return []
    if isinstance(value, list):
        return [str(v) for v in value]
    return [str(value)]


def _render_bullets(value: Any) -> str:
    items = _ensure_list(value)
    if not items:
        return "- (none)"
    return "\n".join(f"- {item}" for item in items)


def _pick_crisis_variant(crisis_key: str) -> dict[str, Any]:
    """
    Deterministic crisis selection:
    - Each crisis must have exactly 1 variant (a single dict in the list).
    - We return that single variant and raise if there are 0 or >1.
    """
    crises_map = TEXTER_CRISES.get("crises", {})
    variants = crises_map.get(crisis_key)

    if not variants:
        raise ValueError(f"Unknown crisis '{crisis_key}' in TEXTER_CRISES['crises']")

    if len(variants) != 1:
        raise ValueError(
            f"Crisis '{crisis_key}' must have exactly 1 variant; found {len(variants)}"
        )

    return variants[0]


def _resolve_variant_name(variant: dict[str, Any], language: str) -> str | None:
    """
    Variant may define:
      - texter_name: "Maria"
      - texter_name: {"en": "Olivia", "es": "María"}
    """
    v = variant.get("texter_name")
    if not v:
        return None

    if isinstance(v, dict):
        # language-specific, fallback to 'en', then any
        candidate = v.get(language) or v.get("en")
        if not candidate and v:
            candidate = next(iter(v.values()))
        return str(candidate).strip() if candidate else None

    return str(v).strip()


def _legacy_to_risk_profile(scenario_config: dict[str, Any]) -> str:
    if "risk_profile" in scenario_config:
        return scenario_config["risk_profile"]

    suicidal_thoughts = scenario_config.get("suicidal_thoughts", "no")
    suicidal_plan = scenario_config.get("suicidal_plan", "no")
    self_injury = scenario_config.get("self_injury", "no")

    if suicidal_thoughts == "no" and self_injury == "no":
        return "none"
    if suicidal_thoughts == "yes" and suicidal_plan == "yes" and self_injury == "no":
        return "active_with_plan"
    if suicidal_thoughts == "yes" and suicidal_plan == "no" and self_injury == "no":
        return "active_no_plan"
    if suicidal_thoughts == "no" and self_injury == "yes":
        return "recent_self_harm_only"
    if suicidal_thoughts == "yes" and suicidal_plan == "no" and self_injury == "yes":
        return "active_no_plan_plus_self_harm"
    if suicidal_thoughts == "yes" and suicidal_plan == "yes" and self_injury == "yes":
        return "active_with_plan_plus_self_harm"

    return "none"


def _get_risk_profile_block(profile_key: str) -> dict[str, Any]:
    profiles = TEXTER_CRISES.get("risk_profiles", {})
    profile = profiles.get(profile_key)

    if not profile:
        raise ValueError(
            f"Unknown risk_profile '{profile_key}' in TEXTER_CRISES['risk_profiles']"
        )

    return profile


def _get_coping_rule(coping_key: str) -> str:
    coping_map = TEXTER_CRISES.get("coping_preferences", {})
    if coping_key not in coping_map:
        raise ValueError(
            f"Unknown coping_preference '{coping_key}' in TEXTER_CRISES['coping_preferences']"
        )
    entry = coping_map[coping_key]
    return _render_bullets(entry.get("coping_preference_rule", []))


def _get_difficult_attitude_rule(difficult_key: str) -> str:
    difficult_map = TEXTER_CRISES.get("difficult_attitude", {})
    entry = difficult_map.get(difficult_key) or difficult_map.get("no", {})
    return _render_bullets(entry.get("difficult_attitude_rule", []))


def _build_case_file(
    scenario_config: dict[str, Any],
    language: str,
    request_texter_name: str | None,
) -> tuple[str, str]:
    """
    Returns: (case_file, resolved_texter_name)

    Deterministic:
      - crisis variant: must be a single item
      - coping_preference: use exactly the key provided (including 'default')
      - no random fallback for coping preference
    """
    crisis_key = scenario_config.get("crisis", "default")
    crisis_variant = _pick_crisis_variant(crisis_key)

    # Resolve name: request > variant > fallback-to-random (optional)
    chosen_name = None

    # A) request name (if valid)
    if request_texter_name:
        chosen_name = _canonicalize_name(request_texter_name, language=language)

    # B) crisis variant name (if valid)
    if not chosen_name:
        variant_name = _resolve_variant_name(crisis_variant, language=language)
        if variant_name:
            chosen_name = _canonicalize_name(variant_name, language=language)

    # C) deterministic fallback choice:
    # If you want absolutely no randomness, replace this with an error.
    if not chosen_name:
        chosen_name = get_random_default_name(DEFAULT_NAMES, language=language)

    risk_profile_key = _legacy_to_risk_profile(scenario_config)
    risk_profile_block = _get_risk_profile_block(risk_profile_key)

    # IMPORTANT CHANGE: do NOT randomize when 'default'
    coping_preference = scenario_config.get("coping_preference", "default")
    difficult_attitude = scenario_config.get("difficult_attitude", "no")

    base_template = TEXTER_CRISES.get("base", "")
    if not base_template:
        raise ValueError("TEXTER_CRISES['base'] not found")

    case_file = base_template.format(
        texter_name=chosen_name,
        first_texter_message=crisis_variant.get("first_texter_message", ""),
        opening=crisis_variant.get("opening", ""),
        core_facts=_render_bullets(crisis_variant.get("core_facts", [])),
        context_facts=_render_bullets(crisis_variant.get("context_facts", [])),
        impact_facts=_render_bullets(crisis_variant.get("impact_facts", [])),
        emotion_facts=_render_bullets(crisis_variant.get("emotion_facts", [])),
        optional_facts=_render_bullets(crisis_variant.get("optional_facts", [])),
        risk_reveal=_render_bullets(risk_profile_block.get("risk_reveal", [])),
        coping_preference_rule=_get_coping_rule(coping_preference),
        difficult_attitude_rule=_get_difficult_attitude_rule(difficult_attitude),
        tone_and_style=crisis_variant.get("tone_and_style", ""),
    )

    return "\n".join(line.rstrip() for line in case_file.splitlines()).strip(), chosen_name


def get_template(
    language: str = "en",
    texter_name: str = None,  # from app_request, if provided
    SEED: str | dict[str, str] = SEED,
    **kwargs,
) -> str:
    """
    Generate the full system prompt using the new CASE FILE prompt style,
    now supporting per-crisis texter_name values from DEFAULT_NAMES.
    """
    template = TEMPLATE.get("BASE", {}).get("description", "")
    if not template:
        raise ValueError("Template for 'BASE' not found in TEMPLATE.")

    case_file, resolved_name = _build_case_file(
        scenario_config=kwargs,
        language=language,
        request_texter_name=texter_name,
    )

    seed_text = (
        SEED.get(language, SEED.get("en", "")) if isinstance(SEED, dict) else SEED
    )

    scenario_seed = seed_text.format(
        language_name=_LANGUAGE_NAMES.get(language, language),
        case_file=case_file,
        texter_name=resolved_name,
    )

    formatted = template.format(current_seed=scenario_seed)

    return "\n".join(line.rstrip() for line in formatted.splitlines()).strip()