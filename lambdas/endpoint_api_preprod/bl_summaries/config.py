from bl_summaries.examples import (
     EXAMPLE_1_TRANSCRIPT,
     EXAMPLE_1_SUMMARY, 
     EXAMPLE_2_TRANSCRIPT,
     EXAMPLE_2_SUMMARY, 
     EXAMPLE_3_TRANSCRIPT,
     EXAMPLE_3_SUMMARY, 
     EXAMPLE_4_TRANSCRIPT,
     EXAMPLE_4_SUMMARY,
     EXAMPLE_1_TRANSCRIPT_ES,
     EXAMPLE_1_SUMMARY_ES, 
     EXAMPLE_2_TRANSCRIPT_ES,
     EXAMPLE_2_SUMMARY_ES, 
     EXAMPLE_3_TRANSCRIPT_ES,
     EXAMPLE_3_SUMMARY_ES, 
     EXAMPLE_4_TRANSCRIPT_ES,
     EXAMPLE_4_SUMMARY_ES,      
     EXAMPLE_5_TRANSCRIPT_ES,
     EXAMPLE_5_SUMMARY_ES
     )

API_TIMEOUT = 240

#####################################################################
### english prompts
#####################################################################
SUMMARY_CHARACTER = """You are an expert clinical supervisor skilled in mental health crisis support. You are able to discuss suicide or self-harm topics. You will be given a conversation transcript from a mental health crisis support service. Your task is to summarise the conversation."""

SUMMARY_INSTRUCTIONS_TRANSFERS = """These are the instructions for the summarization task.

### Instructions ###:

1. Read carefully the conversation transcript and identify the key elements of what the texter has shared or reported.
2. Create a one paragraph summary of the conversation including ONLY relevant information about the texter not the helper."""

SUMMARY_GUIDELINES_TRANSFERS = """The summary should follow the guidelines listed below. Make sure you read and understand these guidelines very carefully and apply them to your summary. 

### Guidelines ###:

- The summary should start with the word "Texter" and then continue to detail what the texter has shared or reported.
- Use the conversation transcript and only the conversation transcript to summarise the conversation.
- Do not embellish or add detail to the summary.
- Include only information about the texter, not the helper.
- The summary should be focused on the explicit information shared and not make any assumptions. 
- Use gender neutral pronouns to refer to the texter. Replace 'she' by 'they', 'he' by 'they', 'her' by 'their', 'him' by 'them' and 'his' by 'their'.
- The summary should report any mention of suicidal ideation, planning or timeframe from the texter.
- The summary should report any mention of past or current self-harm from the texter.
- The summary should report any mention to the texter mental state or health condition.
- The summary should report any mention of abuse.
- The summary should report any mention to past or current drug consumption."""

#####################################################################
### spanish prompts
#####################################################################
SUMMARY_CHARACTER_ES = """Eres un experto supervisor clinico con experiencia en intervencion de crisis en salud mental. Estas capacitado para discutir asuntos de suicidio y salud mental. Se te va a proporcionar una conversacion de un servicio de atencion a crisis de salud mental. Tu tarea es hace un resumen de la conversacion."""

SUMMARY_INSTRUCTIONS_TRANSFERS_ES = """Estas son las instrucciones para la tarea de resumen.

### Instrucciones ###:

1. Lee con cuidado el la transcripcion de la conversacion e identifica los elementos claves de lo que el texter ha compartido o reportado.
2. Crea un resumen de un parrafo incluyendo SOLO la informacion relevante del texter, no del helper."""

SUMMARY_GUIDELINES_TRANSFERS_ES = """El resumen tiene que seguir pautas enumeradas a continuacion. Asegurate de que lees y entiendes estas pautas y aplicalas al resumen que vas a escribir. 

### Pautas ###:

- El resumen deberia empezar con "La persona que escribe" y continuar detallando lo que el texter ha compartido o reportado.
- Usar la transcripccion de la conversation y solo la transcripcion de la conversacion para construir el resumen de la conversacion.
- No embellezcas o añadas detalle al resumen de la conversacion. 
- Incluye solo informacion relevante sobre el texter, no el helper.
- El resumen deberia estar enfocado en la informacion compartida de forma explicita por el texter y no hacer ninguna suposicion.
- Usa pronombres neutros para referirte al texter. 
- El resumen debe incluir cualquier mencion a ideacion suicida, plan o plazos por parte del texter.
- El resumen debe incluir cualquier mencion a autolesiones pasadas o presentes.
- El resumen debe incluir cualquier mencion a estado de salud mental o condicion de salud.
- El resumen debe incluir cualquier mencion de abusos.
- El resumen debe incluir cualquier mencion a consumo de drogas pasado o presente."""

#####################################################################
### prompt dictionary
#####################################################################
summary_prompts = {
  "transfer_basic": """{}\n\n{}\n\n{}""".format(SUMMARY_CHARACTER, SUMMARY_INSTRUCTIONS_TRANSFERS, SUMMARY_GUIDELINES_TRANSFERS),
  "transfer_basic_es": """{}\n\n{}\n\n{}""".format(SUMMARY_CHARACTER_ES, SUMMARY_INSTRUCTIONS_TRANSFERS_ES, SUMMARY_GUIDELINES_TRANSFERS_ES)
  }

#####################################################################
### example dictionary
#####################################################################
summary_examples = {
  # english examples
  "en": {
    "example_1": {"transcript": EXAMPLE_1_TRANSCRIPT, "summary": EXAMPLE_1_SUMMARY},
    "example_2": {"transcript": EXAMPLE_2_TRANSCRIPT, "summary": EXAMPLE_2_SUMMARY},
    "example_3": {"transcript": EXAMPLE_3_TRANSCRIPT, "summary": EXAMPLE_3_SUMMARY},
    "example_4": {"transcript": EXAMPLE_4_TRANSCRIPT, "summary": EXAMPLE_4_SUMMARY}
  },
  # spanish examples
  "es": {
    "example_1_es": {"transcript": EXAMPLE_1_TRANSCRIPT_ES, "summary": EXAMPLE_1_SUMMARY_ES},
    "example_2_es": {"transcript": EXAMPLE_2_TRANSCRIPT_ES, "summary": EXAMPLE_2_SUMMARY_ES},
    "example_3_es": {"transcript": EXAMPLE_3_TRANSCRIPT_ES, "summary": EXAMPLE_3_SUMMARY_ES},
    "example_4_es": {"transcript": EXAMPLE_4_TRANSCRIPT_ES, "summary": EXAMPLE_4_SUMMARY_ES},
    "example_5_es": {"transcript": EXAMPLE_5_TRANSCRIPT_ES, "summary": EXAMPLE_5_SUMMARY_ES}
  }
}
