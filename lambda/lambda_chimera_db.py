"""
lambda_chimera_db.py

AWS Lambda function for cross-account PostgreSQL access
- Runs in data-sandbox account (851725615284) 
- Accesses Chimera PostgreSQL in preprod account (533267194638)
- Uses IAM authentication with cross-account role assumption
"""

import json
import boto3
import psycopg2
import logging
import os
from typing import Dict, Any, Optional

# Configure logging
logger = logging.getLogger()
logger.setLevel(logging.INFO)

class ChimeraDBConnector:
    """Handle cross-account database connections from Lambda"""
    
    def __init__(self):
        # Configuration from environment variables
        self.cross_account_role_arn = os.environ.get(
            'CHIMERA_CROSS_ACCOUNT_ROLE_ARN',
            'arn:aws:iam::533267194638:role/chimera-dev-cross-account-db-chimera_data_eng_ro'
        )
        self.external_id = os.environ.get(
            'CHIMERA_EXTERNAL_ID',
            'hermes-sandbox-chimera-access'
        )
        self.db_endpoint = os.environ.get(
            'CHIMERA_DB_ENDPOINT',
            'shared-chimera-dev-backend.cluster-ro-cbysgk6e0u2x.us-east-1.rds.amazonaws.com'
        )
        self.db_port = int(os.environ.get('CHIMERA_DB_PORT', '5432'))
        self.db_name = os.environ.get('CHIMERA_DB_NAME', 'chimera')
        self.db_user = os.environ.get('CHIMERA_DB_USER', 'chimera_data_eng_ro')
        self.region = os.environ.get('AWS_REGION', 'us-east-1')
        
        # Initialize AWS clients
        self.sts_client = boto3.client('sts', region_name=self.region)
        
    def assume_cross_account_role(self) -> Dict[str, Any]:
        """Assume the cross-account role with external ID"""
        try:
            logger.info(f"Assuming cross-account role: {self.cross_account_role_arn}")
            
            response = self.sts_client.assume_role(
                RoleArn=self.cross_account_role_arn,
                RoleSessionName=f"lambda-chimera-access-{int(__import__('time').time())}",
                ExternalId=self.external_id,
                DurationSeconds=3600  # 1 hour
            )
            
            credentials = response['Credentials']
            logger.info("Successfully assumed cross-account role")
            return credentials
            
        except Exception as e:
            logger.error(f"Failed to assume cross-account role: {e}")
            raise
    
    def generate_db_auth_token(self, credentials: Dict[str, Any]) -> str:
        """Generate RDS IAM auth token using cross-account credentials"""
        try:
            # Create RDS client with assumed role credentials
            rds_client = boto3.client(
                'rds',
                region_name=self.region,
                aws_access_key_id=credentials['AccessKeyId'],
                aws_secret_access_key=credentials['SecretAccessKey'],
                aws_session_token=credentials['SessionToken']
            )
            
            logger.info("Generating database auth token")
            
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
    
    def get_database_connection(self):
        """Get PostgreSQL connection using cross-account IAM auth"""
        try:
            # Step 1: Assume cross-account role
            credentials = self.assume_cross_account_role()
            
            # Step 2: Generate database auth token
            auth_token = self.generate_db_auth_token(credentials)
            
            # Step 3: Create database connection
            logger.info(f"Connecting to database: {self.db_endpoint}:{self.db_port}/{self.db_name}")
            
            connection = psycopg2.connect(
                host=self.db_endpoint,
                port=self.db_port,
                database=self.db_name,
                user=self.db_user,
                password=auth_token,
                sslmode='require',
                connect_timeout=30
            )
            
            logger.info("Successfully connected to database")
            return connection
            
        except Exception as e:
            logger.error(f"Database connection failed: {e}")
            raise

def query_affiliate_data(query_type: str = "count", region_filter: Optional[str] = None) -> Dict[str, Any]:
    """Query affiliate table data"""
    
    db_connector = ChimeraDBConnector()
    
    try:
        with db_connector.get_database_connection() as conn:
            with conn.cursor() as cursor:
                
                if query_type == "count":
                    # Get total count of affiliates
                    sql = "SELECT COUNT(*) FROM affiliate"
                    params = ()
                    
                    if region_filter:
                        sql += " WHERE region_id = %s"
                        params = (region_filter,)
                    
                    cursor.execute(sql, params)
                    result = cursor.fetchone()
                    
                    return {
                        "query_type": "count",
                        "region_filter": region_filter,
                        "total_affiliates": result[0]
                    }
                
                elif query_type == "regional_summary":
                    # Get affiliate distribution by region
                    cursor.execute("""
                        SELECT 
                            region_id,
                            COUNT(*) as affiliate_count,
                            MIN(created_at) as first_created,
                            MAX(created_at) as last_created
                        FROM affiliate 
                        GROUP BY region_id 
                        ORDER BY affiliate_count DESC
                    """)
                    
                    results = cursor.fetchall()
                    
                    return {
                        "query_type": "regional_summary",
                        "regions": [
                            {
                                "region_id": row[0],
                                "affiliate_count": row[1],
                                "first_created": row[2].isoformat() if row[2] else None,
                                "last_created": row[3].isoformat() if row[3] else None
                            }
                            for row in results
                        ]
                    }
                
                elif query_type == "recent_affiliates":
                    # Get recently created affiliates
                    limit = 10  # Default limit
                    
                    cursor.execute("""
                        SELECT id, region_id, name, created_at
                        FROM affiliate 
                        ORDER BY created_at DESC 
                        LIMIT %s
                    """, (limit,))
                    
                    results = cursor.fetchall()
                    
                    return {
                        "query_type": "recent_affiliates",
                        "limit": limit,
                        "affiliates": [
                            {
                                "id": row[0],
                                "region_id": row[1],
                                "name": row[2],
                                "created_at": row[3].isoformat() if row[3] else None
                            }
                            for row in results
                        ]
                    }
                
                else:
                    raise ValueError(f"Unknown query_type: {query_type}")
    
    except Exception as e:
        logger.error(f"Query execution failed: {e}")
        raise

def lambda_handler(event: Dict[str, Any], context) -> Dict[str, Any]:
    """
    Lambda function entry point
    
    Expected event structure:
    {
        "query_type": "count|regional_summary|recent_affiliates",
        "region_filter": "optional_region_id" (only for count queries)
    }
    """
    
    logger.info(f"Lambda function started with event: {json.dumps(event)}")
    
    try:
        # Parse event parameters
        query_type = event.get('query_type', 'count')
        region_filter = event.get('region_filter')
        
        # Execute database query
        result = query_affiliate_data(query_type, region_filter)
        
        # Return successful response
        response = {
            "statusCode": 200,
            "body": {
                "success": True,
                "data": result,
                "timestamp": __import__('datetime').datetime.utcnow().isoformat()
            }
        }
        
        logger.info("Lambda function completed successfully")
        return response
        
    except Exception as e:
        logger.error(f"Lambda function failed: {e}")
        
        # Return error response
        response = {
            "statusCode": 500,
            "body": {
                "success": False,
                "error": str(e),
                "timestamp": __import__('datetime').datetime.utcnow().isoformat()
            }
        }
        
        return response

# Example usage for local testing
if __name__ == "__main__":
    # Test events
    test_events = [
        {"query_type": "count"},
        {"query_type": "count", "region_filter": "US-WEST"},
        {"query_type": "regional_summary"},
        {"query_type": "recent_affiliates"}
    ]
    
    for event in test_events:
        print(f"\n--- Testing event: {event} ---")
        result = lambda_handler(event, None)
        print(json.dumps(result, indent=2))
