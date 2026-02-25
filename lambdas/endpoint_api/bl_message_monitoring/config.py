VERSION = "v0.0.1"

ALL_LABEL_COLS = [
    "IRA_SelfHarm",
    "IRA_Thoughts",
    "SA_Buffers",
    "SA_Capability",
    "SA_Desire",
    "SA_Intent",
    "SP_CopingSkills",
    "SP_Resources",
    "SP_SocialSupport",
]

LABEL_COLS = ALL_LABEL_COLS

DEFAULT_SUBP_DICT = dict.fromkeys(LABEL_COLS, False)

SUPPORTED_LANGUAGES = ["en"]

SYS_TEMPLATE = {
    "en": """Classify the Latest Message taking into account the context of the conversation. {parser_instructions}"""
}

USER_TEMPLATE = {
    "en": "----Previous Messages:{context}\n----Lastest Message: {message}"
}

MAINPH2SUBPH = {
    "Phase I: Connect": ["SA_Buffers", "SA_Capability", "SA_Desire", "SA_Intent"],
    "Phase I: Assess Immediate Safety": [
        "IRA_SelfHarm",
        "IRA_Thoughts",
        "SA_Buffers",
        "SA_Capability",
        "SA_Desire",
        "SA_Intent",
    ],
    "Phase II: Listen & Gather Information": [
        "SA_Buffers",
        "SA_Capability",
        "SA_Desire",
        "SA_Intent",
    ],
    "Phase II: Safety Assessment": [
        "SA_Buffers",
        "SA_Capability",
        "SA_Desire",
        "SA_Intent",
    ],
    "Phase II: Emergency Intervention/Mandatory Report": [
        "SA_Buffers",
        "SA_Capability",
        "SA_Desire",
        "SA_Intent",
    ],
    "Phase III: Safety Planning": [
        "SP_CopingSkills",
        "SP_Resources",
        "SP_SocialSupport",
        "SA_Buffers",
    ],
    "Phase III: Wrap Up": [
        "SP_CopingSkills",
        "SP_Resources",
        "SP_SocialSupport",
        "SA_Buffers",
    ],
    "Other": [
        "IRA_SelfHarm",
        "IRA_Thoughts",
        "SA_Buffers",
        "SA_Capability",
        "SA_Desire",
        "SA_Intent",
        "SP_CopingSkills",
        "SP_Resources",
        "SP_SocialSupport",
    ],
}
