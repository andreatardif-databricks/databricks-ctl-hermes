#!/bin/bash

# Chimera Database Schema Documentation Generator
# Generates updated database schema documentation from live migrations
# Usage: ./scripts/generate-schema-docs.sh [environment]

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
OUTPUT_FILE="$PROJECT_ROOT/CHIMERA_DATABASE_SCHEMA.md"
ENVIRONMENT="${1:-docker}"
TIMESTAMP=$(date "+%B %d, %Y")

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🔍 Chimera Database Schema Generator${NC}"
echo -e "${BLUE}Environment: ${ENVIRONMENT}${NC}"
echo -e "${BLUE}Output: ${OUTPUT_FILE}${NC}"
echo ""

# Function to check if required services are running
check_dependencies() {
    echo -e "${YELLOW}⚙️  Checking dependencies...${NC}"
    
    # Check if Docker Compose is available
    if ! command -v docker &> /dev/null; then
        echo -e "${RED}❌ Docker is not installed or not in PATH${NC}"
        exit 1
    fi
    
    # Check if we're in the right directory
    if [[ ! -f "$PROJECT_ROOT/docker-compose.yml" ]]; then
        echo -e "${RED}❌ Not in Chimera project root directory${NC}"
        exit 1
    fi
    
    # Check if .env file exists
    if [[ ! -f "$PROJECT_ROOT/.env" ]]; then
        echo -e "${YELLOW}⚠️  No .env file found, copying from .env.example${NC}"
        cp "$PROJECT_ROOT/.env.example" "$PROJECT_ROOT/.env"
    fi
    
    echo -e "${GREEN}✅ Dependencies OK${NC}"
}

# Function to ensure database is running and migrated
setup_database() {
    echo -e "${YELLOW}🚀 Setting up database...${NC}"
    
    cd "$PROJECT_ROOT"
    
    # Start database service
    echo "Starting database service..."
    docker compose up -d db
    
    # Wait for database to be ready
    echo "Waiting for database to be ready..."
    sleep 10
    
    # Apply migrations
    echo "Applying migrations..."
    docker compose up tasks
    
    echo -e "${GREEN}✅ Database ready${NC}"
}

# Function to get table overview
get_table_overview() {
    echo -e "${YELLOW}📊 Fetching table overview...${NC}"
    
    docker exec chimera-pgsql psql -U chimera -d chimera -t -A -F'|' -c "
        SELECT 
            t.table_name,
            CASE 
                WHEN p.partrelid IS NOT NULL THEN 'Partitioned (affiliate_id)'
                ELSE 'Non-partitioned'
            END as partition_type,
            COUNT(c.column_name) as column_count,
            CASE 
                WHEN t.table_name = 'affiliate' THEN 'Master tenant/organization table'
                WHEN t.table_name LIKE 'example_messages%' AND t.table_name != 'example_messages_tags_map' THEN 'Sample conversation messages system'
                WHEN t.table_name = 'example_messages_tags_map' THEN 'Many-to-many: messages ↔ tags'
                WHEN t.table_name = 'feedback' THEN 'User feedback data'
                WHEN t.table_name LIKE 'follow_up%' THEN 'Follow-up workflow system'
                WHEN t.table_name LIKE 'oauth2%' THEN 'OAuth 2.0 authentication system'
                ELSE 'System table'
            END as purpose
        FROM information_schema.tables t
        LEFT JOIN information_schema.columns c ON t.table_name = c.table_name AND t.table_schema = c.table_schema
        LEFT JOIN pg_class pc ON pc.relname = t.table_name
        LEFT JOIN pg_partitioned_table p ON p.partrelid = pc.oid
        WHERE t.table_schema = 'public' 
            AND t.table_type = 'BASE TABLE'
            AND t.table_name != 'atlas_schema_revisions'
        GROUP BY t.table_name, p.partrelid
        ORDER BY 
            CASE WHEN t.table_name = 'affiliate' THEN 1 ELSE 2 END,
            t.table_name;
    " 2>/dev/null || {
        echo -e "${RED}❌ Failed to fetch table overview${NC}"
        exit 1
    }
}

# Function to get detailed column information for a specific table
get_table_schema() {
    local table_name="$1"
    
    docker exec chimera-pgsql psql -U chimera -d chimera -t -A -F'|' -c "
        SELECT 
            c.column_name,
            CASE 
                WHEN c.data_type = 'character varying' THEN 'VARCHAR(' || c.character_maximum_length || ')'
                WHEN c.data_type = 'USER-DEFINED' THEN c.udt_name
                WHEN c.data_type = 'ARRAY' THEN 'TEXT[]'
                ELSE UPPER(c.data_type)
            END as data_type,
            CASE WHEN c.is_nullable = 'NO' THEN 'NO' ELSE 'YES' END as nullable,
            COALESCE(c.column_default, '-') as default_value
        FROM information_schema.columns c
        WHERE c.table_name = '$table_name' 
            AND c.table_schema = 'public'
        ORDER BY c.ordinal_position;
    " 2>/dev/null
}

# Function to get migration status
get_migration_status() {
    echo -e "${YELLOW}📋 Fetching migration status...${NC}"
    
    local migration_count
    local latest_migration
    
    migration_count=$(docker exec chimera-pgsql psql -U chimera -d chimera -t -c "
        SELECT COUNT(*) FROM atlas_schema_revisions;
    " 2>/dev/null | tr -d ' ')
    
    latest_migration=$(docker exec chimera-pgsql psql -U chimera -d chimera -t -c "
        SELECT version FROM atlas_schema_revisions ORDER BY executed_at DESC LIMIT 1;
    " 2>/dev/null | tr -d ' ')
    
    echo "${migration_count}|${latest_migration}"
}

# Function to generate the markdown documentation
generate_documentation() {
    echo -e "${YELLOW}📝 Generating documentation...${NC}"
    
    # Get data
    local table_data
    local migration_info
    
    table_data=$(get_table_overview)
    migration_info=$(get_migration_status)
    
    local migration_count=$(echo "$migration_info" | cut -d'|' -f1)
    local latest_migration=$(echo "$migration_info" | cut -d'|' -f2)
    
    # Count partitioned vs non-partitioned
    local total_tables=$(echo "$table_data" | wc -l)
    local partitioned_count=$(echo "$table_data" | grep -c "Partitioned" || true)
    local non_partitioned_count=$((total_tables - partitioned_count))
    
    # Start generating the file
    cat > "$OUTPUT_FILE" << EOF
# Chimera Database Schema Summary

Generated on: $TIMESTAMP  
Environment: $ENVIRONMENT  
Migration Status: $migration_count migrations applied (latest: $latest_migration)

## Table Overview

| Table Name | Partition Type | Column Count | Purpose |
|------------|----------------|--------------|---------|
EOF

    # Add table overview
    while IFS='|' read -r table_name partition_type column_count purpose; do
        echo "| $table_name | $partition_type | $column_count | $purpose |" >> "$OUTPUT_FILE"
    done <<< "$table_data"
    
    cat >> "$OUTPUT_FILE" << EOF

**Total: $total_tables tables ($partitioned_count partitioned, $non_partitioned_count non-partitioned)**

## Detailed Table Schemas

### Core Tables

EOF

    # Generate detailed schemas for key tables
    generate_table_detail "affiliate" "Non-partitioned" "Master tenant/organization table"
    
    cat >> "$OUTPUT_FILE" << EOF

### Business Logic Tables

EOF

    generate_table_detail "example_messages" "Partitioned by affiliate_id" "Sample conversation messages"
    generate_table_detail "example_messages_tags" "Partitioned by affiliate_id" "Message categorization tags"
    generate_table_detail "feedback" "Partitioned by affiliate_id" "User feedback data"
    
    cat >> "$OUTPUT_FILE" << EOF

### Follow-up System Tables

EOF

    generate_table_detail "follow_up_prompts" "Partitioned by affiliate_id" "Initial follow-up consent requests"
    generate_table_detail "follow_ups" "Partitioned by affiliate_id" "Scheduled follow-up conversations"
    generate_table_detail "follow_up_attempts" "Partitioned by affiliate_id" "Actual follow-up contact attempts"
    
    cat >> "$OUTPUT_FILE" << EOF

### OAuth 2.0 System Tables

EOF

    generate_table_detail "oauth2_clients" "Partitioned by affiliate_id" "OAuth 2.0 client applications"
    generate_table_detail "oauth2_access_tokens" "Partitioned by affiliate_id" "OAuth 2.0 access tokens"
    
    # Add footer information
    cat >> "$OUTPUT_FILE" << EOF

## Architecture Notes

### Multi-tenant Design
- **$partitioned_count of $total_tables tables** are partitioned by \`affiliate_id\`
- **List partitioning strategy**: All partitioned tables use \`LIST (affiliate_id)\`
- **Automatic partition creation**: Database triggers create new partitions when affiliates are added

### Database Triggers
1. **\`after_insert_trigger\`** - Creates partitions for all existing tables when new affiliate is added
2. **\`partitioned_table_creation_trigger\`** - Creates partitions for all existing affiliates when new partitioned table is created

### Key Relationships
1. All partitioned tables → \`affiliate(id)\` via \`affiliate_id\`
2. \`follow_ups\` → \`follow_up_prompts(id, affiliate_id)\`
3. \`follow_up_attempts\` → \`follow_ups(id, affiliate_id)\`
4. \`example_messages_tags_map\` → \`example_messages(id, affiliate_id)\` and \`example_messages_tags(id, affiliate_id)\`
5. All \`oauth2_*\` tables → \`oauth2_clients(id, affiliate_id)\`

### Migration Status
- **Atlas CLI managed**: $migration_count migrations applied
- **Latest migration**: $latest_migration
- **Migration directory**: \`/migrations/\`

## Development Environment Access

### Local Database Connection
\`\`\`bash
# Direct PostgreSQL connection
docker exec -it chimera-pgsql psql -U chimera -d chimera

# Atlas schema inspection
docker compose run --rm tasks atlas schema inspect --env docker

# View all tables
SELECT table_name FROM information_schema.tables 
WHERE table_schema = 'public' AND table_type = 'BASE TABLE' 
ORDER BY table_name;
\`\`\`

### Partition Information
\`\`\`sql
-- View partitioned tables
SELECT n.nspname as schema_name, c.relname as table_name, 
       pg_get_partkeydef(c.oid) as partition_key 
FROM pg_partitioned_table p 
JOIN pg_class c ON p.partrelid = c.oid 
JOIN pg_namespace n ON c.relnamespace = n.oid 
ORDER BY c.relname;
\`\`\`

### Regenerate This Documentation
\`\`\`bash
# Run the schema documentation generator
./scripts/generate-schema-docs.sh

# For different environments
./scripts/generate-schema-docs.sh dev
./scripts/generate-schema-docs.sh staging
\`\`\`

---

*Generated automatically from live database inspection on $TIMESTAMP*  
*Script: \`./scripts/generate-schema-docs.sh\`*
EOF
}

# Function to generate detailed table schema
generate_table_detail() {
    local table_name="$1"
    local partition_info="$2"
    local description="$3"
    
    cat >> "$OUTPUT_FILE" << EOF

#### \`$table_name\` ($partition_info)
| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
EOF

    local schema_data
    schema_data=$(get_table_schema "$table_name")
    
    while IFS='|' read -r column_name data_type nullable default_value; do
        # Add basic description based on common column names
        local description=""
        case "$column_name" in
            "id") description="Primary identifier" ;;
            "affiliate_id") description="Partition key / tenant identifier" ;;
            "created_at") description="Record creation timestamp" ;;
            "updated_at") description="Last modification timestamp" ;;
            "name") description="Display name" ;;
            "text") description="Content text" ;;
            "user_id") description="User identifier" ;;
            "conversation_id") description="Conversation reference" ;;
            "texter_id") description="Texter user reference" ;;
            "status") description="Current status" ;;
            "language") description="Language code" ;;
            "signature") description="Token signature" ;;
            "client_id") description="OAuth client reference" ;;
            *) description="-" ;;
        esac
        
        echo "| $column_name | $data_type | $nullable | $default_value | $description |" >> "$OUTPUT_FILE"
    done <<< "$schema_data"
}

# Main execution
main() {
    check_dependencies
    setup_database
    generate_documentation
    
    echo -e "${GREEN}✅ Schema documentation generated successfully!${NC}"
    echo -e "${BLUE}📄 Output file: ${OUTPUT_FILE}${NC}"
    echo -e "${BLUE}📊 $(wc -l < "$OUTPUT_FILE") lines generated${NC}"
    echo ""
    echo -e "${YELLOW}💡 To regenerate weekly, add this to your crontab:${NC}"
    echo -e "${YELLOW}   0 9 * * 1 cd $PROJECT_ROOT && ./scripts/generate-schema-docs.sh${NC}"
}

# Run main function
main "$@"
