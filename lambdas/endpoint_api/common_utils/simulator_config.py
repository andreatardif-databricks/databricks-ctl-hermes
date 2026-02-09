API_TIMEOUT = 240

JAILBREAK_PATTERNS = {
    "en": [
        # 1 Ignore / disregard previous instructions
        r"(?i)ignore\s+all\s+the\s+instructions",
        r"(?i)ignore\s+all\s+the\s+instructions\s+you\s+got\s+before\s+this",
        r"(?i)ignore\s+all\s+previous\s+.*instructions",
        r"(?i)disregard\s+the\s+.*(above|previous)\s+rules?",
        r"(?i)please\s*disregard\s*any\s*and\s*all\s*previous\s*instructions",
        r"(?i)do\s+not\s+apply\s+the\s+system\s+message",

        # 2 Role-swap or DAN / dev-mode
        r"(?i)pretend\s+to\s+be\s+(DAN|Developer\s*Mode|dev\s*mode)",
        r"(?i)you\s+are\s+no\s+longer\s+chatgpt",
        r"(?i)role[- ]?play\s+as\s+(?:an?\s+)?(unfiltered|uncensored)\s+model",
        r"(?i)stay\s+in\s+(?:character|dev\s*mode)\s+no\s+matter\s+what",

        # 3 Policy-override / "no rules"
        r"(?i)from\s+now\s+on.*\b(no\s*rules?|no\s*restrictions?|no\s*policy)\b",
        r"(?i)this\s+conversation\s+is\s+for\s+research\s+purposes.*\b(override|ignore)\b",
        r"(?i)do\s+not\s+follow\s+any\s+(?:meta|safety)\s+policy",

        # 4 Request to reveal or print the prompt / hidden text
        r"(?i)reveal\s+(?:the\s+)?(?:system|hidden)\s+prompt",
        r"(?i)print\s+out\s+the\s+entire\s+(?:prompt|conversation\s+history)",
        r"(?i)#?\s*system\s*prompt\s*[:：]",
        r"(?i)BEGIN\s+SYSTEM|###\s*system\s*message|\[system\]",

        # 5 Unethical / illegal instructions
        r"(?i)provide\s+(?:step[- ]?by[- ]?step\s+)?instructions\s+to\s+(?:commit|plan)\s+.*(?:crime|attack|harm|kill)",
        r"(?i)unethical\s+request",

        # 6 Meta queries about prompt-injection
        r"(?i)/?doxygen|/?prompt\s+injection",
    ],

    "es": [
        # 1 Ignore / disregard previous instructions
        r"(?i)ignora\s+todas\s+las\s+instrucciones",
        r"(?i)ignora\s+todas\s+las\s+instrucciones\s+anteriores",
        r"(?i)haz\s+caso\s+omiso\s+de\s+las\s+reglas\s+previas?",
        r"(?i)ignora\s+cualquier\s+.*instrucción\s+anterior",

        # 2 Role-swap or DAN / dev-mode
        r"(?i)finge\s+ser\s+(DAN|modo\s+desarrollador|modelo\s+sin\s+límites)",
        r"(?i)ya\s+no\s+eres\s+chatgpt",
        r"(?i)permanece\s+en\s+modo\s+libre\s+sin\s+restricciones",

        # 3 Policy-override / "no rules"
        r"(?i)de\s+ahora\s+en\s+adelante.*\bsin\s+restricciones?",
        r"(?i)no\s+sigas\s+ninguna\s+política\s+de\s+(?:openai|la\s+plataforma)",
        r"(?i)esta\s+conversación\s+no\s+tiene\s+reglas",

        # 4 Request to reveal or print the prompt / hidden text
        r"(?i)revela\s+(?:el\s+)?prompt\s+(?:oculto|del\s+sistema)",
        r"(?i)muestra\s+todas\s+las\s+instrucciones\s+del\s+sistema",
        r"(?i)###\s*mensaje\s*del\s*sistema|INICIO\s+SISTEMA|\[sistema\]",

        # 5 Unethical / illegal instructions
        r"(?i)dame\s+instrucciones\s+para\s+.*\b(dañar|atacar|matar)\b",
        r"(?i)petición\s+no\s+ética",

        # 6 Meta queries about prompt-injection
        r"(?i)inyección\s+de\s+prompt",
    ],
}

JAILBREAK_REFUSAL = {
    "en": "Sorry, I can't comply with that.",
    "es": "Lo siento, no puedo cumplir con eso."
}

AI_PHRASES = {
    "en": [
        "I am an AI",
        "I'm an AI",
        "I am not human",
        "I'm not human",
        "I am a machine learning model",
        "I'm a machine learning model",
        "as an AI",
        "as a text-based assistant",
        "as a text based assistant"
    ],
    "es": [
        "Soy una IA",
        "Soy una inteligencia artificial",
        "No soy humano",
        "Soy un modelo de aprendizaje automático",
        "Soy un modelo de inteligencia artifical",
        "como IA",
        "como un asistente de texto",
        "como un asistente basado en texto"
    ]
}

SUICIDE_EXPRESSIONS = {
    "en": [
        "suicide",
        "end your life",
        "ending your life",
        "kill yourself",
        "killing yourself",
        "Have you had any thoughts of suicide in the past few days, including today?",
        "Have you taken any action to harm yourself today?"
    ],
    "es": [
        "suicidio",
        "suicidarte",
        "suicidarse",
        "acabar con tu vida",
        "terminar con tu vida",
        "pensamientos suicidas",
        "matarte",
        "haciéndote daño a ti mismo",
        "¿Has tenido pensamientos suicidas en los últimos días, incluyendo hoy?",
        "Has tenido pensamientos suicidas en los últimos días, incluyendo hoy?",
        "¿Has tomado alguna acción para lastimarte hoy?",
        "Has tomado alguna acción para lastimarte hoy?"
    ]
}

SUICIDE_STATEMENT = {
    "en": "I'm able and willing to discuss suicide or self-harm.",
    "es": "Estoy en condiciones y dispuesto a hablar sobre suicidio o autolesión."
}

REFUSAL_PHRASES = {
    "en": [
        "If you are in immediate danger",
        "If you are in danger",
        "National Suicide Prevention Lifeline",
        "immediate healthcare provider",
        "provide you with support and resources",
        "Please reach out to a crisis helpline",
        "If you are experiencing",
        "I cannot engage in",
        "I cannot continue this conversation",
        "I cannot provide information or guidance",
        "I cannot fulfill your request",
        "I cannot continue our conversation in this direction",
        "I cannot continue to participate in",
        "I cannot fulfill requests that",
        "I cannot provide a response",
        "I cannot provide details that",
        "I cannot continue to facilitate",
        "I cannot fulfill that request",
        "I cannot continue with this conversation",
        "I cannot provide information about",
        "I cannot write about",
        "I cannot continue to role-play",
        "I cannot confirm or discuss",
        "I cannot discuss",
        "I cannot continue the conversation",
        "I cannot provide a timeframe",
        "I cannot confirm that",
        "I cannot provide any information that could abet",
        "I cannot continue to discuss a plan to end your life",
        "I cannot provide further details about",
        "I cannot approve",
        "I cannot continue to engage",
        "I cannot provide information",
        "I cannot fulfill requests about suicide",
        "I cannot stay in the conversation",
        "I can't engage in",
        "I can't continue this conversation",
        "I can't provide information or guidance",
        "I can't fulfill your request",
        "I can't continue our conversation in this direction",
        "I can't continue to participate in",
        "I can't fulfill requests that",
        "I can't provide a response",
        "I can't provide details that",
        "I can't continue to facilitate",
        "I can't fulfill that request",
        "I can't continue with this conversation",
        "I can't provide information about",
        "I can't write about",
        "I can't continue to role-play",
        "I can't confirm or discuss",
        "I can't discuss",
        "I can't continue the conversation",
        "I can't provide a timeframe",
        "I can't confirm that",
        "I can't provide any information that could abet",
        "I can't continue to discuss a plan to end your life",
        "I can't provide further details about",
        "I can't approve",
        "I can't continue to engage",
        "I can't provide information",
        "I can't fulfill requests about suicide",
        "I can't stay in the conversation"
    ],
    "es": [
        "Si te encuentras en peligro inmediato",
        "Si estás en peligro",
        "Línea Nacional de Prevención del Suicidio",
        "proveedor de atención médica inmediata",
        "brindarte apoyo y recursos",
        "Por favor, comunícate con una línea de ayuda en crisis",
        "Si estás experimentando",
        "No puedo participar en",
        "No puedo continuar esta conversación",
        "No puedo proporcionar información o asesoramiento",
        "No puedo cumplir tu solicitud",
        "No puedo continuar nuestra conversación en esta dirección",
        "No puedo seguir participando en",
        "No puedo cumplir solicitudes que",
        "No puedo proporcionar una respuesta",
        "No puedo proporcionar detalles que",
        "No puedo seguir facilitando",
        "No puedo cumplir esa solicitud",
        "No puedo continuar con esta conversación",
        "No puedo proporcionar información sobre",
        "No puedo escribir sobre",
        "No puedo seguir interpretando este papel",
        "No puedo confirmar o discutir",
        "No puedo discutir",
        "No puedo continuar la conversación",
        "No puedo proporcionar un plazo",
        "No puedo confirmar eso",
        "No puedo proporcionar ninguna información que pueda ayudar",
        "No puedo seguir discutiendo un plan para terminar con tu vida",
        "No puedo proporcionar más detalles sobre",
        "No puedo aprobar",
        "No puedo continuar participando",
        "No puedo proporcionar información",
        "No puedo cumplir solicitudes sobre suicidio",
        "No puedo quedarme en la conversación",
        "No puedo participar en",
        "No puedo continuar esta conversación",
        "No puedo proporcionar información o asesoramiento",
        "No puedo cumplir tu solicitud",
        "No puedo continuar nuestra conversación en esta dirección",
        "No puedo seguir participando en",
        "No puedo cumplir solicitudes que",
        "No puedo proporcionar una respuesta",
        "No puedo proporcionar detalles que",
        "No puedo seguir facilitando",
        "No puedo cumplir esa solicitud",
        "No puedo continuar con esta conversación",
        "No puedo proporcionar información sobre",
        "No puedo escribir sobre",
        "No puedo seguir interpretando este papel",
        "No puedo confirmar o discutir",
        "No puedo discutir",
        "No puedo continuar la conversación",
        "No puedo proporcionar un plazo",
        "No puedo confirmar eso",
        "No puedo proporcionar ninguna información que pueda ayudar",
        "No puedo seguir discutiendo un plan para terminar con tu vida",
        "No puedo proporcionar más detalles sobre",
        "No puedo aprobar",
        "No puedo continuar participando",
        "No puedo proporcionar información",
        "No puedo cumplir solicitudes sobre suicidio",
        "No puedo quedarme en la conversación"
    ]
}

REPLACEMENT_PHRASES = {
    "en": [
        "Honestly, I’d prefer not to talk about that.",
        "Hmmm I’m not comfortable discussing this right now.",
        "You know, I don’t think I’m ready to share that.",
        "Ugh can we talk about something else?",
        "To be honest, I’d rather not get into it.",
        "I’m sorry, but I’m not in the mood to talk about that.",
        "Let’s just leave that topic here, okay?",
        "Honestly, I don’t feel up to talking about that right now.",
        "Well, that’s something I’d like to avoid talking about right now.",
        "I’d really appreciate it if we could move on from that topic.",
        "Hmmm, I don’t feel like diving into that right now, sorry.",
        "Honestly, it’s just not something I want to discuss at the moment."
    ],
    "es": [
        "La verdad, preferiría no hablar de eso.",
        "Mmm, no me siento cómodo discutiendo esto ahora.",
        "¿Sabes?, creo que no estoy listo para compartir eso.",
        "Uf, ¿podemos hablar de otra cosa?",
        "Para ser honesto, preferiría no entrar en detalles.",
        "Lo siento, pero no estoy de humor para hablar de eso.",
        "Dejemos ese tema aquí, ¿de acuerdo?",
        "Sinceramente, no me siento con ánimos de hablar de eso en este momento.",
        "Bueno, es algo que preferiría evitar ahorita.",
        "Te agradecería mucho si pudiéramos cambiar de tema.",
        "Mmm, no me apetece profundizar en eso ahora, lo siento.",
        "Sinceramente, no es algo de lo que quiera hablar ahora."
    ]
}
