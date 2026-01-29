import requests
import json

def get_model_version_from_endpoint(endpoint_name, databricks_host, token):
    """Extract model name and version from Databricks serving endpoint"""
    
    headers = {
        'Authorization': f'Bearer {token}',
        'Content-Type': 'application/json'
    }
    
    # Get endpoint details
    url = f"{databricks_host}/api/2.0/serving-endpoints/{endpoint_name}"
    response = requests.get(url, headers=headers)

    if response.status_code == 200:
        endpoint_info = response.json()

        # Extract model version from config
        config = endpoint_info.get('config', {})               
        served_entities = config.get('served_entities', [])
        entity_type = served_entities[0].get('type', [])

        # distinguish between foundation model and uc model
        if entity_type == 'FOUNDATION_MODEL':
            foundation_model = served_entities[0].get('foundation_model', [])
            model_name = foundation_model.get('name')
            print(f"Model: {model_name}")
            return [foundation_model]

        else:     
            served_models = config.get('served_models', [])
            for model in served_models:
                model_name = model.get('model_name')
                model_version = model.get('model_version')
                print(f"Model: {model_name}, Version: {model_version}")            
            return served_models
    else:
        print(f"Error: {response.status_code} - {response.text}")
        return None
