import boto3


def get_endpoint_credentials(workspace, aws_region, ssm_prefix):
    """Return (endpoint_url, bearer_token) for a given SSM prefix."""
    session = boto3.session.Session(region_name=aws_region)
    ssm = session.client("ssm")
    endpoint_url = ssm.get_parameter(Name=f"/{workspace}/{ssm_prefix}/endpoint_url")[
        "Parameter"
    ]["Value"]
    token_arn = ssm.get_parameter(
        Name=f"/{workspace}/{ssm_prefix}/endpoint_bearer_token_link"
    )["Parameter"]["Value"]
    token = session.client("secretsmanager").get_secret_value(SecretId=token_arn)[
        "SecretString"
    ]
    return endpoint_url, token
