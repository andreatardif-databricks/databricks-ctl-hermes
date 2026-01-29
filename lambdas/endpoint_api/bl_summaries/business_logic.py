from bl_summaries.input_processing import parse_app_request
from bl_summaries.prompt_generation import consolidate_messages2generation
from bl_summaries.response_generation import generate_sim
from bl_summaries.response_processing import parse_model_response


def process_app_request(app_request: dict, endpoint_url: str, endpoint_bearer_token: str) -> dict:
    """Process the app request and return the response in the required format."""

    ############################# Input Processing ###################################

    # Parse the app request into model_input and extract the prompt
    model_input, transcript, conversation_id = parse_app_request(app_request)

    model_input = consolidate_messages2generation(model_input, transcript, conversation_id)

    ####################################################################################

    ####################### Output Generation & Processing #############################

    # Generate the assistant's response (summary)
    completion = generate_sim(model_input, endpoint_url, endpoint_bearer_token)

    # Process the raw model response (parse, guardrails, split)
    final_response = parse_model_response(completion, model_input)

    # Format the response for the APP
    response = [{"0": final_response}]

    ####################################################################################

    return response
