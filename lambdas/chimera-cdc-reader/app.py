"""
Chimera CDC Reader Lambda Function
Reads Change Data Capture events from Chimera database
"""
import json
import logging
import os
import boto3
import psycopg2
from contextlib import contextmanager
from typing import Dict, Any, List

# Configure logging
logger = logging.getLogger()
log_level = os.environ.get('LOG_LEVEL', 'INFO')
logger.setLevel(getattr(logging, log_level))

# Configuration from environment variables
AWS_REGION = os.environ.get('AWS_REGION', 'us-east-1')
CROSS_ACCOUNT_ROLE_ARN = os.environ.get('CROSS_ACCOUNT_ROLE_ARN',
    'arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro')
EXTERNAL_ID = os.environ.get('EXTERNAL_ID', 'hermes-sandbox-chimera-access')
DB_ENDPOINT = os.environ.get('DB_ENDPOINT',
    'shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com')
DB_PORT = int(os.environ.get('DB_PORT', '5432'))
DB_NAME = os.environ.get('DB_NAME', 'chimera')
DB_USER = os.environ.get('DB_USER', 'chimera_data_eng_ro')


class ChimeraDBConnection:
    """
    Manages connections to the Chimera database using cross-account IAM authentication.
    """

    def __init__(self):
        self.region = AWS_REGION
        self.cross_account_role_arn = CROSS_ACCOUNT_ROLE_ARN
        self.external_id = EXTERNAL_ID
        self.db_endpoint = DB_ENDPOINT
        self.db_port = DB_PORT
        self.db_name = DB_NAME
        self.db_user = DB_USER
        self.sts_client = boto3.client('sts', region_name=self.region)

    def _assume_cross_account_role(self) -> Dict[str, Any]:
        """
        Assume the cross-account role and return temporary credentials.
        """
        try:
            logger.info(f"Assuming cross-account role: {self.cross_account_role_arn}")

            response = self.sts_client.assume_role(
                RoleArn=self.cross_account_role_arn,
                RoleSessionName=f"chimera-cdc-reader-{int(__import__('time').time())}",
                ExternalId=self.external_id,
                DurationSeconds=900  # 15 minutes
            )

            credentials = response['Credentials']
            logger.info("Successfully assumed cross-account role")
            return credentials

        except Exception as e:
            logger.error(f"Failed to assume cross-account role: {e}")
            raise

    def _generate_db_auth_token(self, credentials: Dict[str, Any]) -> str:
        """
        Generate a database authentication token using temporary credentials.
        """
        try:
            # Create RDS client with temporary credentials
            rds_client = boto3.client(
                'rds',
                region_name=self.region,
                aws_access_key_id=credentials['AccessKeyId'],
                aws_secret_access_key=credentials['SecretAccessKey'],
                aws_session_token=credentials['SessionToken']
            )

            logger.info("Generating database auth token...")

            token = rds_client.generate_db_auth_token(
                DBHostname=self.db_endpoint,
                Port=self.db_port,
                DBUsername=self.db_user
            )

            logger.info("Successfully generated database auth token")
            return token

        except Exception as e:
            logger.error(f"Failed to generate database auth token: {e}")
            raise

    @contextmanager
    def get_connection(self):
        """
        Context manager for database connections.
        """
        conn = None
        try:
            # Get temporary credentials
            credentials = self._assume_cross_account_role()

            # Generate auth token
            auth_token = self._generate_db_auth_token(credentials)

            # Create database connection
            logger.info(f"Connecting to database: {self.db_endpoint}:{self.db_port}/{self.db_name}")

            conn = psycopg2.connect(
                host=self.db_endpoint,
                port=self.db_port,
                database=self.db_name,
                user=self.db_user,
                password=auth_token,
                sslmode='require',
                connect_timeout=10
            )

            logger.info("Successfully connected to database")
            yield conn

        except Exception as e:
            logger.error(f"Database connection failed: {e}")
            raise

        finally:
            if conn:
                conn.close()
                logger.info("Database connection closed")


def query_example_messages(conn, limit: int = 10) -> List[Dict[str, Any]]:
    """
    Query recent example messages from the database.

    Args:
        conn: Database connection
        limit: Number of records to fetch

    Returns:
        List of message records
    """
    query = """
        SELECT
            id,
            affiliate_id,
            text,
            is_favorite,
            language,
            weight
        FROM example_messages
        ORDER BY id DESC
        LIMIT %s
    """

    try:
        with conn.cursor() as cur:
            logger.info(f"Querying example_messages (limit: {limit})")
            cur.execute(query, (limit,))
            columns = [desc[0] for desc in cur.description]
            results = cur.fetchall()

            # Convert to list of dictionaries
            messages = [dict(zip(columns, row)) for row in results]
            logger.info(f"Retrieved {len(messages)} example messages")
            return messages

    except Exception as e:
        logger.error(f"Failed to query example_messages: {e}")
        raise


def query_follow_up_prompts(conn, limit: int = 10) -> List[Dict[str, Any]]:
    """
    Query recent follow-up prompts from the database.

    Args:
        conn: Database connection
        limit: Number of records to fetch

    Returns:
        List of follow-up prompt records
    """
    query = """
        SELECT
            id,
            affiliate_id,
            conversation_id,
            texter_id,
            offered,
            name,
            consented,
            availability,
            language,
            created_at,
            updated_at
        FROM follow_up_prompts
        ORDER BY created_at DESC
        LIMIT %s
    """

    try:
        with conn.cursor() as cur:
            logger.info(f"Querying follow_up_prompts (limit: {limit})")
            cur.execute(query, (limit,))
            columns = [desc[0] for desc in cur.description]
            results = cur.fetchall()

            # Convert to list of dictionaries (handle UUID and datetime serialization)
            prompts = []
            for row in results:
                record = {}
                for col, val in zip(columns, row):
                    if val is not None:
                        # Convert UUID and datetime to strings for JSON serialization
                        record[col] = str(val)
                    else:
                        record[col] = None
                prompts.append(record)

            logger.info(f"Retrieved {len(prompts)} follow-up prompts")
            return prompts

    except Exception as e:
        logger.error(f"Failed to query follow_up_prompts: {e}")
        raise


def lambda_handler(event, context):
    """
    Lambda function handler

    Args:
        event: Event data passed to the function
        context: Runtime information

    Returns:
        dict: Response object with query results
    """
    logger.info("Chimera CDC Reader Lambda invoked")
    logger.info(f"Event: {json.dumps(event, default=str)}")
    logger.info(f"Function ARN: {context.invoked_function_arn}")
    logger.info(f"Request ID: {context.aws_request_id}")

    # Parse parameters from event
    limit = event.get('limit', 10)
    query_messages = event.get('query_messages', True)
    query_prompts = event.get('query_prompts', True)

    try:
        # Create database connection
        db = ChimeraDBConnection()

        result = {
            'statusCode': 200,
            'request_id': context.aws_request_id,
            'function': context.function_name,
            'data': {}
        }

        # Query the database
        with db.get_connection() as conn:
            # Query example messages
            if query_messages:
                logger.info("Fetching example messages...")
                messages = query_example_messages(conn, limit=limit)
                result['data']['example_messages'] = {
                    'count': len(messages),
                    'records': messages
                }

            # Query follow-up prompts
            if query_prompts:
                logger.info("Fetching follow-up prompts...")
                prompts = query_follow_up_prompts(conn, limit=limit)
                result['data']['follow_up_prompts'] = {
                    'count': len(prompts),
                    'records': prompts
                }

        logger.info(f"Successfully completed queries. Messages: {result['data'].get('example_messages', {}).get('count', 0)}, Prompts: {result['data'].get('follow_up_prompts', {}).get('count', 0)}")

        return {
            'statusCode': 200,
            'body': json.dumps(result, default=str)
        }

    except Exception as e:
        logger.error(f"Lambda execution failed: {e}", exc_info=True)
        return {
            'statusCode': 500,
            'body': json.dumps({
                'error': str(e),
                'request_id': context.aws_request_id,
                'function': context.function_name
            })
        }
