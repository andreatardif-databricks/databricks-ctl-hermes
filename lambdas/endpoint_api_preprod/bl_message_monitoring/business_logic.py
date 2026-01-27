from bl_message_monitoring.input_processing import parse_app_request
from bl_message_monitoring.prompt_generation import consolidate_messages2generation
from bl_message_monitoring.response_generation import generate_sim
from bl_message_monitoring.response_processing import process_model_response


def process_app_request(app_request: dict, endpoint_url: str, endpoint_bearer_token: str) -> dict:
    """Process the app request and return the response in the required format."""

    ############################# Input Processing ###################################

    # Parse the app request into model_input and extract the prompt
    model_input = parse_app_request(app_request)

    # Retrieve the language early
    model_input = consolidate_messages2generation(model_input)

    ####################################################################################

    ####################### Output Generation & Processing #############################

    # Generate the assistant's response (texter's reply)
    completion = generate_sim(model_input, endpoint_url, endpoint_bearer_token)

    # Process the raw model response (parse, guardrails, split)
    final_response = process_model_response(completion, model_input)

    # Format the response for the APP
    response = {"predictions":
        [{
            "0": final_response
        }]
    }

    ####################################################################################

    return response
