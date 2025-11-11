"""
Lambda function to query Chimera database and log results to CloudWatch.

This function:
1. Assumes a cross-account IAM role to access Chimera
2. Generates an RDS IAM authentication token
3. Connects to the Chimera PostgreSQL database
4. Queries the affiliate table
5. Logs results to CloudWatch Logs
"""

import json
import logging
import os
import boto3
import psycopg2

# Configure logging
logger = logging.getLogger()
logger.setLevel(logging.INFO)

# Environment variables
DB_HOST = os.environ['DB_HOST']
DB_PORT = int(os.environ.get('DB_PORT', '5432'))
DB_NAME = os.environ['DB_NAME']
DB_USER = os.environ['DB_USER']
CROSS_ACCOUNT_ROLE_ARN = os.environ['CROSS_ACCOUNT_ROLE_ARN']
EXTERNAL_ID = os.environ['EXTERNAL_ID']
AWS_REGION = os.environ.get('AWS_REGION', 'us-east-1')


def assume_cross_account_role():
    """Assume the cross-account role to access Chimera."""
    logger.info(f"Assuming role: {CROSS_ACCOUNT_ROLE_ARN}")

    sts_client = boto3.client('sts')

    response = sts_client.assume_role(
        RoleArn=CROSS_ACCOUNT_ROLE_ARN,
        RoleSessionName='chimera-lambda-query',
        ExternalId=EXTERNAL_ID
    )

    credentials = response['Credentials']
    logger.info("Successfully assumed cross-account role")

    return credentials


def generate_db_auth_token(credentials):
    """Generate RDS IAM authentication token."""
    logger.info(f"Generating RDS auth token for {DB_USER}@{DB_HOST}")

    # Create RDS client with assumed role credentials
    rds_client = boto3.client(
        'rds',
        region_name=AWS_REGION,
        aws_access_key_id=credentials['AccessKeyId'],
        aws_secret_access_key=credentials['SecretAccessKey'],
        aws_session_token=credentials['SessionToken']
    )

    token = rds_client.generate_db_auth_token(
        DBHostname=DB_HOST,
        Port=DB_PORT,
        DBUsername=DB_USER,
        Region=AWS_REGION
    )

    logger.info("Successfully generated RDS auth token")
    return token


def query_chimera_database(token):
    """Connect to Chimera database and query the affiliate table."""
    logger.info(f"Connecting to database: {DB_NAME} at {DB_HOST}:{DB_PORT}")

    connection = None
    try:
        # Connect to the database
        connection = psycopg2.connect(
            host=DB_HOST,
            port=DB_PORT,
            database=DB_NAME,
            user=DB_USER,
            password=token,
            sslmode='require',
            connect_timeout=10
        )

        logger.info("Successfully connected to database")

        # Create cursor and execute query
        cursor = connection.cursor()

        # Query affiliate table (limit to 10 rows for logging)
        query = """
            SELECT id, name, created_at, updated_at
            FROM affiliate
            ORDER BY id
            LIMIT 10;
        """

        logger.info(f"Executing query: {query.strip()}")
        cursor.execute(query)

        # Fetch results
        results = cursor.fetchall()
        column_names = [desc[0] for desc in cursor.description]

        logger.info(f"Query returned {len(results)} rows")

        # Convert results to list of dicts for better logging
        results_list = []
        for row in results:
            row_dict = dict(zip(column_names, row))
            # Convert datetime objects to strings for JSON serialization
            for key, value in row_dict.items():
                if hasattr(value, 'isoformat'):
                    row_dict[key] = value.isoformat()
            results_list.append(row_dict)

        # Log results
        for idx, row in enumerate(results_list, 1):
            logger.info(f"Row {idx}: {json.dumps(row)}")

        cursor.close()

        return {
            'row_count': len(results),
            'columns': column_names,
            'data': results_list
        }

    except psycopg2.Error as e:
        logger.error(f"Database error: {e}")
        raise

    finally:
        if connection:
            connection.close()
            logger.info("Database connection closed")


def lambda_handler(event, context):
    """
    Lambda handler function.

    Args:
        event: Lambda event object
        context: Lambda context object

    Returns:
        dict: Response with status and query results
    """
    logger.info("=== Lambda function started ===")
    logger.info(f"Event: {json.dumps(event)}")

    try:
        # Step 1: Assume cross-account role
        credentials = assume_cross_account_role()

        # Step 2: Generate RDS auth token
        token = generate_db_auth_token(credentials)

        # Step 3: Query database
        query_results = query_chimera_database(token)

        # Success response
        response = {
            'statusCode': 200,
            'body': json.dumps({
                'message': 'Successfully queried Chimera database',
                'database': DB_NAME,
                'table': 'affiliate',
                'row_count': query_results['row_count'],
                'columns': query_results['columns'],
                'sample_data': query_results['data'][:5]  # First 5 rows only
            }, default=str)
        }

        logger.info("=== Lambda function completed successfully ===")
        return response

    except Exception as e:
        logger.error(f"Lambda execution failed: {str(e)}", exc_info=True)

        return {
            'statusCode': 500,
            'body': json.dumps({
                'message': 'Error querying Chimera database',
                'error': str(e)
            })
        }
