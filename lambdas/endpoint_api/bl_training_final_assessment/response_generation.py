from common_utils.simulator_response_utils import check_arguments, _generate_sim
from bl_training_final_assessment.config import SCENARIOS, SUPPORTED_LANGUAGES

def generate_sim(model_input: dict, endpoint_url: str, endpoint_bearer_token: str) -> dict:
    """Generate a response from the LLM and return the raw completion response."""
    
    check_arguments(model_input, SCENARIOS, SUPPORTED_LANGUAGES)

    return _generate_sim(model_input, endpoint_url, endpoint_bearer_token)
