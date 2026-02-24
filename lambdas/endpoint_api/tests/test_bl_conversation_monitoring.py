"""Tests for bl_conversation_monitoring — input validation & quality indicator logic."""

import json
from unittest.mock import patch

import numpy as np
import pandas as pd

import bl_conversation_monitoring.main as bl_cm_main
from bl_conversation_monitoring.proxy_generation import (
    _normalize_pos,
    _to_python_scalar,
    a_1_3,
)
from bl_conversation_monitoring.utils import (
    clean_text,
    has_phrases_general,
    search_n_tag,
)

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------


def _make_event(body):
    return {"body": body if isinstance(body, str) else json.dumps(body)}


def _make_messages_df(messages):
    """Build a DataFrame matching the shape expected by proxy_generation.

    Each message dict should have: role, message, and optionally tags (list).
    """
    df = pd.DataFrame(messages)
    if "tags" not in df.columns:
        df["tags"] = [[] for _ in range(len(df))]
    return df


# ---------------------------------------------------------------------------
# Input edge cases (function_handler level)
# ---------------------------------------------------------------------------


def test_event_without_body_key_returns_400_with_missing_message():
    result = bl_cm_main.function_handler(
        event={}, workspace="ctl-dev", aws_region="us-east-1"
    )
    assert result["statusCode"] == 400
    assert "missing" in result["body"].lower()


def test_malformed_json_string_in_body_returns_400():
    event = _make_event("{{not json")
    result = bl_cm_main.function_handler(
        event=event, workspace="ctl-dev", aws_region="us-east-1"
    )
    assert result["statusCode"] == 400


def test_empty_string_body_returns_400_because_it_cannot_be_parsed_as_json():
    event = _make_event("")
    result = bl_cm_main.function_handler(
        event=event, workspace="ctl-dev", aws_region="us-east-1"
    )
    assert result["statusCode"] == 400


# ---------------------------------------------------------------------------
# Output shape
# ---------------------------------------------------------------------------


def test_successful_request_returns_200_with_list_containing_quality_indicators():
    fake_response = [{"0": {"conversation_id": "c1", "quality_indicators": {}}}]

    with patch(
        "bl_conversation_monitoring.main.process_app_request",
        return_value=fake_response,
    ):
        event = _make_event({"conversation_id": "c1", "messages": []})
        result = bl_cm_main.function_handler(
            event=event, workspace="ctl-dev", aws_region="us-east-1"
        )

    assert result["statusCode"] == 200
    body = json.loads(result["body"])
    assert isinstance(body, list)
    assert "0" in body[0]
    assert "quality_indicators" in body[0]["0"]


def test_unhandled_exception_in_business_logic_is_caught_and_returns_500():
    with patch(
        "bl_conversation_monitoring.main.process_app_request",
        side_effect=KeyError("bad column"),
    ):
        event = _make_event({"messages": []})
        result = bl_cm_main.function_handler(
            event=event, workspace="ctl-dev", aws_region="us-east-1"
        )

    assert result["statusCode"] == 500


# ---------------------------------------------------------------------------
# Quality indicator 1.3A — IRA_Thoughts in first 7 helper messages
# ---------------------------------------------------------------------------


def test_indicator_1_3a_is_true_when_ira_thoughts_tagged_within_first_7_helper_messages():
    """IRA_Thoughts tagged on helper msg #2 (within threshold of 7) -> True."""
    msgs = []
    helper_count = 0
    for i in range(10):
        role = "helper" if i % 2 == 0 else "texter"
        if role == "helper":
            tags = ["IRA_Thoughts"] if helper_count == 2 else []
            helper_count += 1
        else:
            tags = []
        msgs.append({"role": role, "message": f"msg {i}", "tags": tags})
    df = _make_messages_df(msgs)
    result = a_1_3(df)
    assert result["1.3A"] is True


def test_indicator_1_3a_is_false_when_ira_thoughts_first_appears_after_helper_message_threshold():
    """IRA_Thoughts first appears on helper msg #8 (after threshold) -> False."""
    msgs = []
    helper_count = 0
    for i in range(20):
        role = "helper" if i % 2 == 0 else "texter"
        if role == "helper":
            tags = ["IRA_Thoughts"] if helper_count == 8 else []
            helper_count += 1
        else:
            tags = []
        msgs.append({"role": role, "message": f"msg {i}", "tags": tags})
    df = _make_messages_df(msgs)
    result = a_1_3(df)
    assert result["1.3A"] is False


def test_indicator_1_3a_is_none_when_not_enough_helper_messages_to_determine_result():
    """Only 3 helper messages and no IRA_Thoughts -> None (pending)."""
    msgs = [
        {"role": "helper", "message": "hi", "tags": []},
        {"role": "texter", "message": "hey", "tags": []},
        {"role": "helper", "message": "how are you", "tags": []},
        {"role": "texter", "message": "bad", "tags": []},
        {"role": "helper", "message": "tell me more", "tags": []},
    ]
    df = _make_messages_df(msgs)
    result = a_1_3(df)
    assert result["1.3A"] is None


# ---------------------------------------------------------------------------
# Quality indicator 1.3B — IRA_SelfHarm in first 7 helper messages
# ---------------------------------------------------------------------------


def test_indicator_1_3b_is_true_when_ira_selfharm_tagged_within_first_7_helper_messages():
    msgs = []
    helper_count = 0
    for i in range(14):
        role = "helper" if i % 2 == 0 else "texter"
        if role == "helper":
            tags = ["IRA_SelfHarm"] if helper_count == 5 else []
            helper_count += 1
        else:
            tags = []
        msgs.append({"role": role, "message": f"msg {i}", "tags": tags})
    df = _make_messages_df(msgs)
    result = a_1_3(df)
    assert result["1.3B"] is True


def test_indicator_1_3b_is_false_when_no_ira_selfharm_after_7_or_more_helper_messages():
    """7+ helper messages, no IRA_SelfHarm -> False."""
    msgs = []
    for i in range(16):
        role = "helper" if i % 2 == 0 else "texter"
        msgs.append({"role": role, "message": f"msg {i}", "tags": []})
    df = _make_messages_df(msgs)
    result = a_1_3(df)
    assert result["1.3B"] is False


# ---------------------------------------------------------------------------
# Quality indicator 1.3E — order + distance
# ---------------------------------------------------------------------------


def test_indicator_1_3e_is_true_when_thoughts_before_selfharm_within_max_distance():
    """Thoughts at pos 2, selfharm at pos 4 (distance 2, within max 3) -> True."""
    msgs = []
    helper_count = 0
    for i in range(14):
        role = "helper" if i % 2 == 0 else "texter"
        if role == "helper":
            if helper_count == 2:
                tags = ["IRA_Thoughts"]
            elif helper_count == 4:
                tags = ["IRA_SelfHarm"]
            else:
                tags = []
            helper_count += 1
        else:
            tags = []
        msgs.append({"role": role, "message": f"msg {i}", "tags": tags})
    df = _make_messages_df(msgs)
    result = a_1_3(df)
    assert result["1.3E"] is True


def test_indicator_1_3e_is_false_when_selfharm_asked_before_thoughts_wrong_order():
    """SelfHarm at pos 1, Thoughts at pos 3 -> wrong order -> False."""
    msgs = []
    helper_count = 0
    for i in range(14):
        role = "helper" if i % 2 == 0 else "texter"
        if role == "helper":
            if helper_count == 1:
                tags = ["IRA_SelfHarm"]
            elif helper_count == 3:
                tags = ["IRA_Thoughts"]
            else:
                tags = []
            helper_count += 1
        else:
            tags = []
        msgs.append({"role": role, "message": f"msg {i}", "tags": tags})
    df = _make_messages_df(msgs)
    result = a_1_3(df)
    assert result["1.3E"] is False


def test_indicator_1_3e_is_false_when_thoughts_and_selfharm_are_more_than_3_messages_apart():
    """Thoughts at pos 0, selfharm at pos 5 (distance 5, exceeds max 3+1) -> False."""
    msgs = []
    helper_count = 0
    for i in range(14):
        role = "helper" if i % 2 == 0 else "texter"
        if role == "helper":
            if helper_count == 0:
                tags = ["IRA_Thoughts"]
            elif helper_count == 5:
                tags = ["IRA_SelfHarm"]
            else:
                tags = []
            helper_count += 1
        else:
            tags = []
        msgs.append({"role": role, "message": f"msg {i}", "tags": tags})
    df = _make_messages_df(msgs)
    result = a_1_3(df)
    assert result["1.3E"] is False


def test_indicator_1_3e_is_none_when_neither_thoughts_nor_selfharm_asked_yet():
    """No thoughts, no selfharm, few messages -> None."""
    msgs = [
        {"role": "helper", "message": "hi", "tags": []},
        {"role": "texter", "message": "hey", "tags": []},
    ]
    df = _make_messages_df(msgs)
    result = a_1_3(df)
    assert result["1.3E"] is None


# ---------------------------------------------------------------------------
# Utility: _to_python_scalar
# ---------------------------------------------------------------------------


def test_to_python_scalar_converts_numpy_bool_to_python_bool():
    assert _to_python_scalar(np.bool_(True)) is True
    assert isinstance(_to_python_scalar(np.bool_(True)), bool)


def test_to_python_scalar_converts_numpy_int64_to_python_int():
    assert _to_python_scalar(np.int64(5)) == 5
    assert isinstance(_to_python_scalar(np.int64(5)), int)


def test_to_python_scalar_returns_none_unchanged():
    assert _to_python_scalar(None) is None


def test_to_python_scalar_returns_native_python_bool_unchanged():
    assert _to_python_scalar(False) is False


# ---------------------------------------------------------------------------
# Utility: _normalize_pos
# ---------------------------------------------------------------------------


def test_normalize_pos_returns_minus_one_unchanged_for_not_found_sentinel():
    assert _normalize_pos(-1) == -1


def test_normalize_pos_converts_numpy_int64_to_python_int():
    assert _normalize_pos(np.int64(3)) == 3
    assert isinstance(_normalize_pos(np.int64(3)), int)


# ---------------------------------------------------------------------------
# Utility: search_n_tag
# ---------------------------------------------------------------------------


def test_search_n_tag_returns_index_of_first_message_with_matching_tag():
    df = _make_messages_df(
        [
            {"role": "helper", "message": "a", "tags": []},
            {"role": "helper", "message": "b", "tags": ["IRA_Thoughts"]},
            {"role": "helper", "message": "c", "tags": ["IRA_Thoughts"]},
        ]
    )
    assert search_n_tag(df, tags2filter=["IRA_Thoughts"], n=0) == 1


def test_search_n_tag_returns_minus_one_when_no_messages_have_the_tag():
    df = _make_messages_df(
        [
            {"role": "helper", "message": "a", "tags": []},
        ]
    )
    assert search_n_tag(df, tags2filter=["IRA_Thoughts"], n=0) == -1


# ---------------------------------------------------------------------------
# Utility: clean_text
# ---------------------------------------------------------------------------


def test_clean_text_replaces_double_underscores_and_single_underscores_with_spaces():
    assert "_" not in clean_text("some__text_here")


def test_clean_text_converts_uppercase_to_lowercase():
    assert clean_text("HELLO") == "hello"


def test_clean_text_removes_punctuation_characters():
    assert clean_text("hello!") == "hello"


# ---------------------------------------------------------------------------
# Utility: has_phrases_general
# ---------------------------------------------------------------------------


def test_has_phrases_general_matches_standard_thoughts_question_regex():
    from bl_conversation_monitoring.config import STANDARD_THOUGHTS_QUESTION

    msg = "have you had any thoughts of suicide in the past few days, including today?"
    assert has_phrases_general(msg, [STANDARD_THOUGHTS_QUESTION]) is True


def test_has_phrases_general_returns_false_when_no_phrase_matches():
    assert has_phrases_general("just a normal message", [r"suicide"]) is False


def test_has_phrases_general_matches_unicode_curly_apostrophe_against_straight_apostrophe():
    """Unicode curly apostrophe should match straight apostrophe pattern."""
    assert has_phrases_general("you\u2019re great", [r"you're"]) is True
