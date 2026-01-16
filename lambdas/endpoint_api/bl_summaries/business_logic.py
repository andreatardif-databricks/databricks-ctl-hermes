from bl_summaries.input_processing import parse_app_request
from bl_summaries.prompt_generation import initialize_summary_instruction, add_examples, add_conversation_transcript
from bl_summaries.response_generation import generate_sim
from bl_summaries.response_processing import parse_model_response
from bl_summaries.config import summary_prompts, summary_examples, API_TIMEOUT

def process_app_request(app_request: dict, endpoint_url: str, endpoint_bearer_token: str) -> dict:
    """Process the app request and return the response in the required format."""

    ############################# Input Processing ###################################

    # Parse the app request into model_input and extract the prompt
    model_input, prompt, conversation_id = parse_app_request(app_request)

    # Initialize the summary instruction (adds the system message)
    model_input = initialize_summary_instruction(model_input, conversation_id, summary_prompts)

    # Append the examples of conversations with suicidal ideation as user/assistant message pairs
    model_input = add_examples(model_input, conversation_id, summary_examples)

    # Append the conversation transcript as user message
    model_input = add_conversation_transcript(model_input, conversation_id, prompt)

    ####################################################################################

    ####################### Output Generation & Processing #############################

    # Generate the assistant's response (summary)
    completion = generate_sim(model_input, endpoint_url, endpoint_bearer_token, API_TIMEOUT)

    # Process the raw model response (parse, guardrails, split)
    final_response = parse_model_response(completion)

    # Format the response for the APP
    response = {"predictions": [{"generated_text": final_response}]}

    ####################################################################################

    return response
