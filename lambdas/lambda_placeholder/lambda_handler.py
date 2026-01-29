"""
Placeholder Lambda handler for initial Terraform deployment.
This minimal handler allows Terraform to provision Zip-based Lambdas.
It is immediately replaced by actual application code via CI/CD (GitHub Actions).
"""


def handler(event, context):
    return {
        "statusCode": 503,
        "body": "Lambda provisioned by Terraform. Deploy application code via GitHub Actions.",
    }
