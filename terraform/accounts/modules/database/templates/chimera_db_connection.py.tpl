#!/usr/bin/env python3
"""
chimera_db_connection.py - Python module for connecting to Chimera database

This module provides a class for connecting to the Chimera PostgreSQL database
from the data-sandbox account using cross-account IAM authentication.

Usage:
    from chimera_db_connection import ChimeraDBConnection
    
    db = ChimeraDBConnection()
    with db.get_connection() as conn:
        with conn.cursor() as cur:
            cur.execute("SELECT current_user, current_database()")
            result = cur.fetchone()
            print(f"Connected as: {result[0]} to database: {result[1]}")
"""

import boto3
import psycopg2
import json
import logging
from contextlib import contextmanager
from typing import Optional, Dict, Any

# Configure logging
logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


class ChimeraDBConnection:
    """
    A class for managing connections to the Chimera database using cross-account IAM auth.
    """
    
    def __init__(self, region: str = "${region}"):
        """
        Initialize the database connection manager.
        
        Args:
            region: AWS region where the database resides
        """
        self.region = region
        self.cross_account_role_arn = "${cross_account_role_arn}"
        self.external_id = "${external_id}"
        self.db_endpoint = "${database_endpoint}"
        self.db_port = ${database_port}
        self.db_name = "${database_name}"
        self.db_user = "${database_user}"
        
        # Initialize boto3 client
        self.sts_client = boto3.client('sts', region_name=self.region)
        self._temp_credentials = None
        
    def _assume_cross_account_role(self) -> Dict[str, Any]:
        """
        Assume the cross-account role and return temporary credentials.
        
        Returns:
            Dictionary containing temporary AWS credentials
            
        Raises:
            Exception: If role assumption fails
        """
        try:
            logger.info(f"Assuming cross-account role: {self.cross_account_role_arn}")
            
            response = self.sts_client.assume_role(
                RoleArn=self.cross_account_role_arn,
                RoleSessionName=f"hermes-db-access-{int(__import__('time').time())}",
                ExternalId=self.external_id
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
        
        Args:
            credentials: Temporary AWS credentials from role assumption
            
        Returns:
            Database authentication token
            
        Raises:
            Exception: If token generation fails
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
        
        Yields:
            psycopg2 database connection
            
        Example:
            with db.get_connection() as conn:
                with conn.cursor() as cur:
                    cur.execute("SELECT * FROM my_table LIMIT 10")
                    results = cur.fetchall()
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
                sslmode='require'  # Always use SSL for RDS connections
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
    
    def test_connection(self) -> bool:
        """
        Test the database connection.
        
        Returns:
            True if connection successful, False otherwise
        """
        try:
            with self.get_connection() as conn:
                with conn.cursor() as cur:
                    cur.execute("SELECT current_user, current_database(), version()")
                    result = cur.fetchone()
                    logger.info(f"Connection test successful - User: {result[0]}, Database: {result[1]}")
                    return True
                    
        except Exception as e:
            logger.error(f"Connection test failed: {e}")
            return False


# Example usage
if __name__ == "__main__":
    # Create database connection instance
    db = ChimeraDBConnection()
    
    # Test connection
    if db.test_connection():
        print("✅ Database connection test passed!")
        
        # Example query
        try:
            with db.get_connection() as conn:
                with conn.cursor() as cur:
                    cur.execute("""
                        SELECT table_name, table_type 
                        FROM information_schema.tables 
                        WHERE table_schema = 'public' 
                        LIMIT 10
                    """)
                    
                    tables = cur.fetchall()
                    print("\n📋 Available tables:")
                    for table in tables:
                        print(f"  - {table[0]} ({table[1]})")
                        
        except Exception as e:
            print(f"❌ Error querying database: {e}")
    else:
        print("❌ Database connection test failed!")
