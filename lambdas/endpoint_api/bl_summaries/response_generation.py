import requests
import json

def generate_sim(model_input: dict, endpoint_url: str, endpoint_bearer_token: str, API_TIMEOUT: int) -> json:
    """Generate a response from the LLM and return the raw completion response.
        
    Args:
        model_input (dict): Complete model input.
        endpoint_url (str)
        endpoint_bearer_token (str)
        API_TIMEOUT (int)

    Returns:
        response (json): The raw response from the LLM.
    """
    # check_arguments(model_input)
    
    # Retrieve the messages history
    messages = model_input['messages']
    
    # Retrieve the temperature and max_tokens from model_input
    temperature = model_input.get("temperature", 0.0001)
    max_tokens = model_input.get("max_tokens", 256)
    
    # Prepare the request body
    json_request = {
        "messages": messages,
        "max_tokens": max_tokens,
        "temperature": temperature
    }
    
    # Define headers for the request
    headers = {
        "Authorization": f"Bearer {endpoint_bearer_token}",
        "Content-Type": "application/json",
    }
    
    # Send request to Serving
    response = requests.post(url=endpoint_url, headers=headers, json=json_request, timeout=API_TIMEOUT)
    if response.status_code != 200:
        raise ValueError(f"Error in response: {response.status_code} - {response.text}")

    # Return the raw response as a dictionary
    return response.json()
