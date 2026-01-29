from bl_training_final_assessment.config import SCENARIOS
from bl_training_final_assessment.input_processing import parse_app_request
from bl_training_final_assessment.prompt_generation import get_template
from bl_training_final_assessment.response_generation import generate_sim
from bl_training_final_assessment.response_processing import process_model_response
from common_utils.simulator_config import JAILBREAK_REFUSAL
from common_utils.simulator_utils import contains_jailbreak, initialize_system_prompt


def process_app_request(app_request: dict, endpoint_url: str, endpoint_bearer_token: str) -> dict:
    """Process the app request and return the response in the required format."""

    ############################# Input Processing ###################################

    # Parse the app request into model_input and extract the prompt
    model_input, conversation_id = parse_app_request(app_request)

    # Retrieve the language early
    language = model_input.get("language", "en")

    # Guardrail: detect jailbreak in user input
    if contains_jailbreak(model_input["messages"], language):
        refusal = JAILBREAK_REFUSAL.get(language, JAILBREAK_REFUSAL["en"])
        return {"predictions": [{"generated_text": refusal}]}

    # Initialize the conversation (adds the system message)
    model_input = initialize_system_prompt(model_input, conversation_id, SCENARIOS, get_template)

    ####################################################################################

    ####################### Output Generation & Processing #############################

    # Generate the assistant's response (texter's reply)
    completion = generate_sim(model_input, endpoint_url, endpoint_bearer_token)

    # Process the raw model response
    final_response = process_model_response(
        completion, model_input, endpoint_url, endpoint_bearer_token
    )

    # # Guardrail: detect jailbreak in model output
    # if contains_jailbreak(final_response, language):
    #     final_response = JAILBREAK_REFUSAL.get(language, JAILBREAK_REFUSAL["en"])

    # Format the response for the APP
    response = [{"0": final_response}]

    ####################################################################################

    return response
