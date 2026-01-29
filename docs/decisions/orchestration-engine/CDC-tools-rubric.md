# CDC Tools Rubric

## Acceptance Criteria

1. Support all our data sources
    - Platform DB - MySQL bin logs
    - Chimera - PostgreSQL
    - Salesforce
    - HTTP Endpoints
    - App logs
    - Flow logs
    - Jira
    - Github
2. Automated setup & deployment
    - Preferably using Terraform
    - If not, API/SDK based
3. Automated configuration
    - CI/CD friendly
    - API/SDK based
4. Incremental, bulk & backfill options
5. Scalability
    - If running on our own hardware, check if it runs on ECS, Fargate, EC2 etc., so we can use scaling group or configure scaling
    - Can handle 10K, 100K and 1M transactions
6. Encryption
    - At rest
    - In flight
7. SSO to Control Plane
    - Tile in Okta?
8. Cost
    - Pricing model
    - Cost per connection?
    - Cost for throughput?
