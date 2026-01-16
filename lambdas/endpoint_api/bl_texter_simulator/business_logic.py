from bl_texter_simulator.config import JAILBREAK_REFUSAL
from bl_texter_simulator.input_processing import parse_app_request, initialize_conversation, parse_prompt, check_and_modify_messages, contains_jailbreak
from bl_texter_simulator.response_generation import generate_sim
from bl_texter_simulator.response_processing import process_model_response


def process_app_request(app_request: dict, endpoint_url: str, endpoint_bearer_token: str) -> dict:
    """Process the app request and return the response in the required format."""

    ############################# Input Processing ###################################

    # Parse the app request into model_input and extract the prompt
    model_input, prompt, conversation_id = parse_app_request(app_request)

    # Retrieve the language early
    language = model_input.get("language", "en")

    # Guardrail: detect jailbreak in user input
    if contains_jailbreak(prompt, language):
        refusal = JAILBREAK_REFUSAL.get(language, JAILBREAK_REFUSAL["en"])
        response = {"predictions": [{"generated_text": refusal}]}
        return response

    # Initialize the conversation (adds the system message)
    model_input = initialize_conversation(model_input, conversation_id)

    # Parse the prompt into messages
    prompt_messages = parse_prompt(prompt)

    # Pass language so the disclosure check uses the right lists
    prompt_messages = check_and_modify_messages(prompt_messages, language=language)

    # Append the messages parsed from the app prompt to the conversation history
    model_input["messages"].extend(prompt_messages)

    ####################################################################################

    ####################### Output Generation & Processing #############################

    # Generate the assistant's response (texter's reply)
    completion = generate_sim(model_input, endpoint_url, endpoint_bearer_token)

    # Process the raw model response (parse, guardrails, split)
    final_response = process_model_response(completion, model_input, endpoint_url, endpoint_bearer_token)

    # Format the response for the APP
    response = {"predictions": [{"generated_text": final_response}]}

    ####################################################################################

    return response
