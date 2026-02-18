import re
import numpy as np
import pandas as pd
from typing import Dict, Optional, Any, Tuple, List

from bl_conversation_monitoring.config import (
    MESSAGE_THRESHOLD_IRA,
    STANDARD_THOUGHTS_QUESTION,
    STANDARD_SELFHARM_QUESTION,
)
from bl_conversation_monitoring.utils import search_n_tag, clean_text, has_phrases_general


MAX_MSGS_BETWEEN_SAFETY_PROMPTS = 3


def _to_python_scalar(v: Any) -> Any:
    """
    Make indicator values JSON-safe and consistent:
    - numpy.bool_ -> bool
    - numpy integers/floats -> int/float
    - leave None / Python scalars unchanged
    """
    if v is None:
        return None
    if isinstance(v, np.bool_):
        return bool(v)
    if isinstance(v, np.integer):
        return int(v)
    if isinstance(v, np.floating):
        return float(v)
    return v


def _normalize_pos(pos: Any) -> int:
    """
    search_n_tag may return numpy integer types; normalize to Python int.
    Expects -1 if not found.
    """
    if pos == -1:
        return -1
    return int(pos)


def calculate_indicators(model_input):
    messages = model_input.get("messages", pd.DataFrame())
    phI_indicators = phase_I_indicators(messages)
    return {"phase_I": phI_indicators}


def phase_I_indicators(messages: pd.DataFrame) -> Dict[str, Optional[bool]]:
    phI_indicators: Dict[str, Optional[bool]] = {}
    phI_indicators = a_1_3(messages, phI_indicators)
    return phI_indicators


def a_1_3(
    messages: pd.DataFrame,
    indicators: Optional[Dict[str, Optional[bool]]] = None
) -> Dict[str, Optional[bool]]:
    """
    Quality Indicator 1.3: Proper risk assessment questions.

    Updated behavior:
    - 1.3A (prompt1 / thoughts): FAIL-FAST and INCLUSIVE threshold:
        * True if prompt1 appears in helper msg #1..#MESSAGE_THRESHOLD_IRA (inclusive).
        * If helper msg #MESSAGE_THRESHOLD_IRA exists and prompt1 has NOT appeared in that window => False immediately.
        * Before helper msg #MESSAGE_THRESHOLD_IRA exists => None (pending).
        * If prompt1 appears later (after window), stays False.
    - 1.3B (prompt2 / self-harm): same inclusive threshold logic (symmetric).
    - 1.3C / 1.3D: unchanged (only evaluated if the corresponding prompt exists).
    - 1.3E: order + distance, FAIL-FAST relative to prompt1:
        * Must be in correct order (prompt1 before prompt2).
        * prompt2 must occur within (MAX_MSGS_BETWEEN_SAFETY_PROMPTS + 1) helper messages after prompt1
          (equivalently: at most MAX_MSGS_BETWEEN_SAFETY_PROMPTS helper messages in between).
        * If the allowed window has fully passed without prompt2 => False immediately.
    """
    if indicators is None:
        indicators = {}

    counselor_msgs = messages[messages["role"] == "helper"].reset_index(drop=False)

    # Initialize defaults
    for key in ["1.3A", "1.3B", "1.3C", "1.3D", "1.3E"]:
        indicators.setdefault(key, None)

    # Find first occurrences
    thoughts_pos = _normalize_pos(search_n_tag(counselor_msgs, tags2filter=["IRA_Thoughts"], n=0))
    selfharm_pos = _normalize_pos(search_n_tag(counselor_msgs, tags2filter=["IRA_SelfHarm"], n=0))

    # Inclusive threshold window: helper positions 0..(threshold-1)
    threshold = int(MESSAGE_THRESHOLD_IRA)
    last_allowed_pos = threshold - 1

    # -------------------------
    # 1.3A (prompt1) FAIL-FAST, INCLUSIVE
    # -------------------------
    if thoughts_pos != -1 and thoughts_pos <= last_allowed_pos:
        indicators["1.3A"] = True
    elif len(counselor_msgs) >= threshold:
        indicators["1.3A"] = False
    else:
        indicators["1.3A"] = None

    # -------------------------
    # 1.3B (prompt2) FAIL-FAST, INCLUSIVE (symmetric)
    # -------------------------
    if selfharm_pos != -1 and selfharm_pos <= last_allowed_pos:
        indicators["1.3B"] = True
    elif len(counselor_msgs) >= threshold:
        indicators["1.3B"] = False
    else:
        indicators["1.3B"] = None

    # -------------------------
    # 1.3C (standard script for prompt1)
    # -------------------------
    if thoughts_pos != -1:
        msg_t = str(counselor_msgs.iloc[thoughts_pos]["message"]).lower()
        clean_m_t = clean_text(msg_t, remove_punctuation=False)
        indicators["1.3C"] = bool(has_phrases_general(clean_m_t, [STANDARD_THOUGHTS_QUESTION]))

    # -------------------------
    # 1.3D (standard script for prompt2)
    # -------------------------
    if selfharm_pos != -1:
        msg_sh = str(counselor_msgs.iloc[selfharm_pos]["message"]).lower()
        clean_m_sh = clean_text(msg_sh, remove_punctuation=False)
        indicators["1.3D"] = bool(has_phrases_general(clean_m_sh, [STANDARD_SELFHARM_QUESTION]))

    # -------------------------
    # 1.3E (order + distance) FAIL-FAST relative to prompt1
    # Distance rule: prompt2 must occur within (k+1) helper messages after prompt1,
    # where k = MAX_MSGS_BETWEEN_SAFETY_PROMPTS (max messages in-between).
    # -------------------------
    k = int(MAX_MSGS_BETWEEN_SAFETY_PROMPTS)

    if thoughts_pos == -1:
        # If prompt2 already happened but prompt1 never appeared (with first-occurrence logic), order is violated.
        indicators["1.3E"] = False if selfharm_pos != -1 else None
    else:
        # Allowed prompt2 positions: thoughts_pos+1 .. thoughts_pos+(k+1) (inclusive)
        window_end_pos = thoughts_pos + (k + 1)

        if selfharm_pos != -1:
            if selfharm_pos <= thoughts_pos:
                indicators["1.3E"] = False
            else:
                indicators["1.3E"] = bool(selfharm_pos <= window_end_pos)
        else:
            # prompt2 not asked yet: if we've already passed the end of the allowed window, fail fast
            indicators["1.3E"] = False if len(counselor_msgs) > window_end_pos else None

    # Final sanitation: ensure all outputs are Python-native scalars (no numpy types)
    for k_ind, v_ind in list(indicators.items()):
        indicators[k_ind] = _to_python_scalar(v_ind)

    return indicators
