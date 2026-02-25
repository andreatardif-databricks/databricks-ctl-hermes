import boto3


def get_endpoint_credentials(aws_region, endpoint_url_ssm_name, token_ssm_name):
    """Return (endpoint_url, bearer_token) given fully-resolved SSM parameter names."""
    session = boto3.session.Session(region_name=aws_region)
    ssm = session.client("ssm")
    endpoint_url = ssm.get_parameter(Name=endpoint_url_ssm_name)["Parameter"]["Value"]
    token_arn = ssm.get_parameter(Name=token_ssm_name)["Parameter"]["Value"]
    token = session.client("secretsmanager").get_secret_value(SecretId=token_arn)[
        "SecretString"
    ]
    return endpoint_url, token
