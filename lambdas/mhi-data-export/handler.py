"""
MHI Data Export Lambda Handler

This Lambda function exports data from Aurora MySQL to Parquet format
and uploads it to MHI's S3 bucket via cross-account role assumption.

DATA-1732: MHI Data Export Infrastructure
"""

import json
import logging
import os
from datetime import datetime
from typing import Any

import boto3
import pymysql
import pyarrow as pa
import pyarrow.parquet as pq

# Configure logging
logger = logging.getLogger()
logger.setLevel(os.environ.get("LOG_LEVEL", "INFO"))

# Environment variables
DB_SECRET_ARN = os.environ.get("DB_SECRET_ARN")
S3_BUCKET_NAME = os.environ.get("S3_BUCKET_NAME")
DESTINATION_PREFIX = os.environ.get("DESTINATION_PREFIX", "ctl-data-exports/")
CROSS_ACCOUNT_ROLE_ARN = os.environ.get("CROSS_ACCOUNT_ROLE_ARN")
EXTERNAL_ID = os.environ.get("EXTERNAL_ID")
SECRETS_MANAGER_ENDPOINT = os.environ.get("SECRETS_MANAGER_ENDPOINT")


def get_secrets_client() -> boto3.client:
    """Get Secrets Manager client using VPC endpoint if available."""
    if SECRETS_MANAGER_ENDPOINT:
        return boto3.client(
            "secretsmanager",
            endpoint_url=SECRETS_MANAGER_ENDPOINT,
        )
    return boto3.client("secretsmanager")


def get_db_credentials() -> dict[str, Any]:
    """Retrieve database credentials from Secrets Manager."""
    client = get_secrets_client()
    response = client.get_secret_value(SecretId=DB_SECRET_ARN)
    return json.loads(response["SecretString"])


def get_cross_account_s3_client() -> boto3.client:
    """Get S3 client with cross-account credentials."""
    if not CROSS_ACCOUNT_ROLE_ARN:
        # No cross-account, use default credentials
        return boto3.client("s3")

    sts = boto3.client("sts")
    assume_kwargs = {
        "RoleArn": CROSS_ACCOUNT_ROLE_ARN,
        "RoleSessionName": "mhi-data-export-lambda",
    }
    if EXTERNAL_ID:
        assume_kwargs["ExternalId"] = EXTERNAL_ID

    credentials = sts.assume_role(**assume_kwargs)["Credentials"]

    return boto3.client(
        "s3",
        aws_access_key_id=credentials["AccessKeyId"],
        aws_secret_access_key=credentials["SecretAccessKey"],
        aws_session_token=credentials["SessionToken"],
    )


def connect_to_database(credentials: dict[str, Any]) -> pymysql.Connection:
    """Create connection to Aurora MySQL."""
    return pymysql.connect(
        host=credentials["host"],
        port=int(credentials.get("port", 3306)),
        user=credentials["username"],
        password=credentials["password"],
        database=credentials.get("database", "platform"),
        cursorclass=pymysql.cursors.DictCursor,
        connect_timeout=30,
        read_timeout=300,
    )


def execute_query(connection: pymysql.Connection, query: str) -> list[dict]:
    """Execute query and return results."""
    with connection.cursor() as cursor:
        cursor.execute(query)
        return cursor.fetchall()


def write_parquet_to_s3(
    data: list[dict],
    s3_client: boto3.client,
    bucket: str,
    key: str,
) -> dict[str, Any]:
    """Convert data to Parquet and upload to S3."""
    if not data:
        return {"records": 0, "uploaded": False}

    # Convert to PyArrow table
    table = pa.Table.from_pylist(data)

    # Write to buffer
    buffer = pa.BufferOutputStream()
    pq.write_table(table, buffer, compression="snappy")

    # Upload to S3
    s3_client.put_object(
        Bucket=bucket,
        Key=key,
        Body=buffer.getvalue().to_pybytes(),
        ContentType="application/octet-stream",
    )

    return {
        "records": len(data),
        "uploaded": True,
        "s3_uri": f"s3://{bucket}/{key}",
    }


def handler(event: dict[str, Any], context: Any) -> dict[str, Any]:
    """
    Lambda handler for MHI data export.

    Event payload (example):
    {
        "query": "SELECT * FROM table WHERE created_at >= '2024-01-01'",
        "output_filename": "export_2024.parquet"
    }

    Returns:
    {
        "statusCode": 200,
        "body": {
            "records_exported": 1000,
            "s3_uri": "s3://bucket/prefix/file.parquet",
            "execution_time_ms": 5000
        }
    }
    """
    start_time = datetime.now()
    logger.info("Starting MHI data export")
    logger.info(f"Event: {json.dumps(event)}")

    try:
        # Validate required environment variables
        if not DB_SECRET_ARN:
            raise ValueError("DB_SECRET_ARN environment variable not set")
        if not S3_BUCKET_NAME:
            raise ValueError("S3_BUCKET_NAME environment variable not set")

        # Get query from event or use default
        query = event.get("query")
        if not query:
            raise ValueError("No query provided in event payload")

        output_filename = event.get(
            "output_filename",
            f"export_{datetime.now().strftime('%Y%m%d_%H%M%S')}.parquet",
        )

        # Get credentials and connect
        logger.info("Retrieving database credentials")
        db_creds = get_db_credentials()

        logger.info("Connecting to database")
        connection = connect_to_database(db_creds)

        try:
            # Execute query
            logger.info("Executing query")
            data = execute_query(connection, query)
            logger.info(f"Query returned {len(data)} records")

            # Get cross-account S3 client
            logger.info("Getting cross-account S3 client")
            s3_client = get_cross_account_s3_client()

            # Write to S3
            s3_key = f"{DESTINATION_PREFIX.rstrip('/')}/{output_filename}"
            logger.info(f"Writing to s3://{S3_BUCKET_NAME}/{s3_key}")
            result = write_parquet_to_s3(data, s3_client, S3_BUCKET_NAME, s3_key)

        finally:
            connection.close()

        execution_time_ms = int((datetime.now() - start_time).total_seconds() * 1000)

        response = {
            "statusCode": 200,
            "body": {
                "records_exported": result.get("records", 0),
                "s3_uri": result.get("s3_uri"),
                "execution_time_ms": execution_time_ms,
            },
        }
        logger.info(f"Export complete: {json.dumps(response)}")
        return response

    except Exception as e:
        logger.exception(f"Export failed: {e}")
        return {
            "statusCode": 500,
            "body": {
                "error": str(e),
                "error_type": type(e).__name__,
            },
        }
