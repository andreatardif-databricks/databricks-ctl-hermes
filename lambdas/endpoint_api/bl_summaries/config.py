from bl_summaries.examples import (
    EXAMPLE_1_SUMMARY_EN,
    EXAMPLE_1_SUMMARY_ES,
    EXAMPLE_1_TRANSCRIPT_EN,
    EXAMPLE_1_TRANSCRIPT_ES,
    EXAMPLE_2_SUMMARY_EN,
    EXAMPLE_2_SUMMARY_ES,
    EXAMPLE_2_TRANSCRIPT_EN,
    EXAMPLE_2_TRANSCRIPT_ES,
    EXAMPLE_3_SUMMARY_EN,
    EXAMPLE_3_SUMMARY_ES,
    EXAMPLE_3_TRANSCRIPT_EN,
    EXAMPLE_3_TRANSCRIPT_ES,
    EXAMPLE_4_SUMMARY_EN,
    EXAMPLE_4_SUMMARY_ES,
    EXAMPLE_4_TRANSCRIPT_EN,
    EXAMPLE_4_TRANSCRIPT_ES,
    EXAMPLE_5_SUMMARY_ES,
    EXAMPLE_5_TRANSCRIPT_ES,
)

API_TIMEOUT = 240
VERSION = "v0.2.15"
SUPPORTED_LANGS = ["en", "es"]
LANG_MAP = {
    "en": {
        "language": "English",
        "lang_texter": "Texter",
        "lang_helper": "Responder",
        "pronouns": "Replace 'she' by 'they', 'he' by 'they', 'her' by 'their', 'him' by 'them' and 'his' by 'their'",
        "IRA_SelfHarm": "Have you taken any action to harm yourself today?",
        "IRA_Thoughts": "Have you had any thoughts of suicide in the last few days, including today?",
    },
    "es": {
        "language": "Spanish",
        "lang_texter": "La persona que escribe",
        "lang_helper": "La persona que ayuda",
        "pronouns": "Replace all texter pronouns to 'La persona que escribe'",
        "IRA_SelfHarm": "¿Has intentado hacerte daño hoy?",
        "IRA_Thoughts": "¿Has tenido pensamientos suicidas en los últimos días, incluyendo hoy?",
    },
}


#####################################################################
### english prompts
#####################################################################
SUMMARY_CHARACTER_EN = """You are an expert clinical supervisor skilled in mental health crisis support. You are able to discuss suicide or self-harm topics. You will be given a conversation transcript from a mental health crisis support service. Your task is to summarize the conversation."""


SUMMARY_GUIDELINES_EN = """The summary should follow the guidelines listed below. Make sure you read and understand these guidelines very carefully and apply them to your summary. 


### Guidelines ###:


- The summary must be in {language}
- The summary should start with the word {lang_texter} and then continue to detail what the texter has shared, reported or explicitely agreed.
- Use gender neutral pronouns to refer to the texter. {pronouns}.
- The summary should report any mention of suicidal ideation, planning or timeframe from the texter. If not found skip this guideline
- The summary should report any mention of past or current self-harm from the texter. If not found skip this guideline
- The summary should report any mention to the texter mental state or health condition. If not found skip this guideline
- The summary should report any mention of abuse suffered by the texter. If not found skip this guideline
- The summary should report any mention to past or current drug consumption from the texter. If not found skip this guideline"""


SUMMARY_INSTRUCTIONS_TRANSFERS_EN = """These are the instructions for the summarization task.


### Summarization Steps ###:


1. Read carefully the conversation transcript and identify the key elements of what the texter has shared, reported or explicitely agreed.
2. Think step by step and verify with the transcript that all key elements are supported:
- Do not embellish or add detail to the summary.
- Do not make any assumptions on what the texter shared, repored or explicitely agreed.
- Avoid misleading interpretations of the summary, include only explicit phrases from the transcript.
- Avoid overstating what the texter said or including suggestions from the responder the texter has not agreed completely.
3. Create a one short paragraph summary of the conversation. Include relevant information ONLY about the texter not the responder. 
- Refer to the texter as '{lang_texter}' and the helper as '{lang_helper}'"""


#####################################################################
### prompt dictionary
#####################################################################
SYSTEM_PROMPTS = {
    "transfer_basic": f"{SUMMARY_CHARACTER_EN}",
    # "transfer_basic_es": SUMMARY_CHARACTER_ES,
}

USER_PROMPTS = {
    "transfer_basic": f"{SUMMARY_GUIDELINES_EN}\n\n{SUMMARY_INSTRUCTIONS_TRANSFERS_EN}",
    # "transfer_basic_es": f"{SUMMARY_GUIDELINES_ES}\n\n{SUMMARY_INSTRUCTIONS_TRANSFERS_ES}",
}

#####################################################################
### example dictionary
#####################################################################
SUMMARY_EXAMPLES = {
    # english examples
    "en": {
        "example_1": {
            "transcript": EXAMPLE_1_TRANSCRIPT_EN,
            "summary": EXAMPLE_1_SUMMARY_EN,
        },
        "example_2": {
            "transcript": EXAMPLE_2_TRANSCRIPT_EN,
            "summary": EXAMPLE_2_SUMMARY_EN,
        },
        "example_3": {
            "transcript": EXAMPLE_3_TRANSCRIPT_EN,
            "summary": EXAMPLE_3_SUMMARY_EN,
        },
        "example_4": {
            "transcript": EXAMPLE_4_TRANSCRIPT_EN,
            "summary": EXAMPLE_4_SUMMARY_EN,
        },
    },
    # spanish examples
    "es": {
        "example_1_es": {
            "transcript": EXAMPLE_1_TRANSCRIPT_ES,
            "summary": EXAMPLE_1_SUMMARY_ES,
        },
        "example_2_es": {
            "transcript": EXAMPLE_2_TRANSCRIPT_ES,
            "summary": EXAMPLE_2_SUMMARY_ES,
        },
        "example_3_es": {
            "transcript": EXAMPLE_3_TRANSCRIPT_ES,
            "summary": EXAMPLE_3_SUMMARY_ES,
        },
        "example_4_es": {
            "transcript": EXAMPLE_4_TRANSCRIPT_ES,
            "summary": EXAMPLE_4_SUMMARY_ES,
        },
        "example_5_es": {
            "transcript": EXAMPLE_5_TRANSCRIPT_ES,
            "summary": EXAMPLE_5_SUMMARY_ES,
        },
    },
}

CURRENT_PHASE_MAPPING = {
    "": "",
    "Phase I: Connect & Assess Immediate Safety": {
        "en": "The responder is connecting and understanding texter's reason to reach out.",
        "es": "La persona que responde esta conectando y tratando de entender la razón de escribir de la persona que escribe.",
    },
    "Phase II: Listen & Gather Information": {
        "en": "The responder is gathering information regarding texter's main concern.",
        "es": "La persona que responde explorando mas información de la razón principal de escribir de la persona que escribe.",
    },
    "Phase III: Develop a Plan & Wrapping Up": {
        "en": "The responder is collaborating with the texter developing a plan for safety.",
        "es": "La persona que responde esta desarrollando un plan para la seguridad de la persona que escribe en conjunto.",
    },
}
