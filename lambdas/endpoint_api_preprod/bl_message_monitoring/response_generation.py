from openai import OpenAI
import logging
logger = logging.getLogger(__name__)
logger.setLevel(logging.INFO)

def generate_sim(model_input: dict, endpoint_url: str, endpoint_bearer_token: str) -> str:
    """Generate a response from the LLM and return the raw completion response.
        
    Args:
        model_input (dict): Complete model input.
        endpoint_url (str)
        endpoint_bearer_token (str)
    Returns:
        response (json): The raw response from the LLM.
    """ 
    # Retrieve the messages history
    messages = model_input['messages']

    base_url = endpoint_url.split("serving-endpoints/")[0] + "serving-endpoints/"
    model_endpoint = endpoint_url.split("serving-endpoints/")[1].split("/")[0]

    client = OpenAI(
        base_url = base_url,
        api_key = endpoint_bearer_token,
    )
    
    # Retrieve the temperature and max_tokens from model_input
    temperature = model_input.get("temperature", 0)
    max_tokens = model_input.get("max_tokens", 512)

    response = client.chat.completions.create(
        model=model_endpoint,  # Replace with your model
        messages=messages,
        temperature=temperature,
        max_tokens=max_tokens
    )

    # Return the raw response as a dictionary
    logging.info(f"Response from model is {response.choices[0].message.content}")
    return response.choices[0].message.content
