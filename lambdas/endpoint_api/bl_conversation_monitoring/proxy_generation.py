import re
from typing import Dict, List, Tuple

import pandas as pd

from bl_conversation_monitoring.config import (
    MESSAGE_THRESHOLD_IRA,
    STANDARD_SELFHARM_QUESTION,
    STANDARD_THOUGHTS_QUESTION,
)
from bl_conversation_monitoring.utils import clean_text, has_phrases_general, search_n_tag


def calculate_indicators(model_input):
    messages = model_input.get("messages", pd.DataFrame())
    phI_indicators = phase_I_indicators(messages)
    total_indicators = {"phase_I": phI_indicators}
    return total_indicators


def phase_I_indicators(messages):
    phI_indicators = {}
    phI_indicators = a_1_3(messages, phI_indicators)
    return phI_indicators


def a_1_3(messages: pd.DataFrame, indicators: Dict[str, bool] = {}) -> pd.DataFrame:
    """
    Check Quality Indicator 1.3: Proper risk assessment questions.

    Evaluates multiple aspects of risk assessment:
    - 1.3A/B: Asked within 7 messages from counselor
    - 1.3C/D: Used standard scripted questions
    - 1.3E: Asked thoughts before self-harm

    Args:
        messages: DataFrame of conversation messages
        indicators: Dictionary with previous results, default empty

    Returns:
        Updated indicators with 1.3A-E indicators
    """
    counselor_msgs = messages[messages["role"] == "helper"].reset_index()
    thoughts = search_n_tag(counselor_msgs, tags2filter=["IRA_Thoughts"], n=0)
    selfharm = search_n_tag(counselor_msgs, tags2filter=["IRA_SelfHarm"], n=0)

    # Check if either question was not asked at all
    indicators.update({f"1.3{chr(x)}": None for x in range(ord("A"), ord("E") + 1)})

    if thoughts == -1 and selfharm == -1:
        if len(counselor_msgs) > MESSAGE_THRESHOLD_IRA:
            indicators.update({"1.3A": False})

    if thoughts != -1:
        x_t = counselor_msgs.iloc[thoughts]
        message_t = x_t["message"].lower()
        # Check if asked within threshold
        if thoughts < MESSAGE_THRESHOLD_IRA:
            indicators.update({"1.3A": True})
        else:
            indicators.update({"1.3A": False})
        # Check if standard script was used
        clean_m_t = clean_text(message_t, remove_punctuation=False)
        if has_phrases_general(clean_m_t, [STANDARD_THOUGHTS_QUESTION]):
            indicators.update({"1.3C": True})
        else:
            indicators.update({"1.3C": False})

    if selfharm != -1:
        x_sh = counselor_msgs.iloc[selfharm]
        message_sh = x_sh["message"].lower()
        # Check if asked within threshold
        if selfharm < MESSAGE_THRESHOLD_IRA:
            indicators.update({"1.3B": True})
        else:
            indicators.update({"1.3B": False})
        # Check if standard script was used
        clean_m_sh = clean_text(message_sh, remove_punctuation=False)
        if has_phrases_general(clean_m_sh, [STANDARD_SELFHARM_QUESTION]):
            indicators.update({"1.3D": True})
        else:
            indicators.update({"1.3D": False})

    # If both questions were asked, evaluate quality
    if thoughts != -1 and selfharm != -1:
        # Check ordering: thoughts should be asked before self-harm
        if thoughts < selfharm:
            indicators.update({"1.3E": True})
        else:
            indicators.update({"1.3E": False})
    # post process
    th = indicators.get("1.3A")
    sh = indicators.get("1.3B")
    indicators["1.3A"] = th and sh
    return indicators
