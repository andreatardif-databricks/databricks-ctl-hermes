# Chimera Database Schema Summary

Generated on: September 23, 2025

## Table Overview

| Table Name | Partition Type | Column Count | Purpose |
|------------|----------------|--------------|---------|
| affiliate | Non-partitioned | 4 | Master tenant/organization table |
| example_messages | Partitioned (affiliate_id) | 6 | Sample conversation messages |
| example_messages_tags | Partitioned (affiliate_id) | 4 | Message categorization tags |
| example_messages_tags_map | Partitioned (affiliate_id) | 3 | Many-to-many: messages ↔ tags |
| feedback | Partitioned (affiliate_id) | 3 | User feedback data |
| follow_up_attempts | Partitioned (affiliate_id) | 8 | Actual follow-up contact attempts |
| follow_up_prompts | Partitioned (affiliate_id) | 11 | Initial follow-up consent requests |
| follow_ups | Partitioned (affiliate_id) | 10 | Scheduled follow-up conversations |
| oauth2_access_tokens | Partitioned (affiliate_id) | 14 | OAuth 2.0 access tokens |
| oauth2_auth_codes | Partitioned (affiliate_id) | 14 | OAuth 2.0 authorization codes |
| oauth2_clients | Partitioned (affiliate_id) | 14 | OAuth 2.0 client applications |
| oauth2_jti_blacklist | Partitioned (affiliate_id) | 3 | Revoked JWT token IDs |
| oauth2_pkce | Partitioned (affiliate_id) | 14 | OAuth 2.0 PKCE challenges |
| oauth2_refresh_tokens | Partitioned (affiliate_id) | 15 | OAuth 2.0 refresh tokens |

**Total: 14 tables (13 partitioned, 1 non-partitioned)**

## Detailed Table Schemas

### Core Tables

#### `affiliate` (Non-partitioned)
| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
| id | VARCHAR(10) | NO | - | Unique affiliate identifier |
| region_id | VARCHAR(10) | NO | - | Geographic region |
| name | VARCHAR(255) | NO | - | Affiliate display name |
| created_at | TIMESTAMP | NO | CURRENT_TIMESTAMP | Record creation time |

### Business Logic Tables

#### `example_messages` (Partitioned by affiliate_id)
| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
| id | SERIAL | NO | nextval(...) | Auto-increment ID |
| affiliate_id | VARCHAR(10) | NO | - | Partition key |
| text | TEXT | NO | - | Message content |
| is_favorite | BOOLEAN | NO | false | Favorite flag |
| language | VARCHAR(10) | YES | 'en' | Message language |
| weight | INTEGER | YES | 0 | Prioritization weight |

#### `example_messages_tags` (Partitioned by affiliate_id)
| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
| id | SERIAL | NO | nextval(...) | Auto-increment ID |
| affiliate_id | VARCHAR(10) | NO | - | Partition key |
| name | TEXT | NO | - | Tag name |
| language | VARCHAR(10) | YES | 'en' | Tag language |

#### `example_messages_tags_map` (Partitioned by affiliate_id)
| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
| example_message_id | INTEGER | NO | - | FK to example_messages |
| affiliate_id | VARCHAR(10) | NO | - | Partition key |
| example_message_tag_id | INTEGER | NO | - | FK to example_messages_tags |

#### `feedback` (Partitioned by affiliate_id)
| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
| id | SERIAL | NO | nextval(...) | Auto-increment ID |
| affiliate_id | VARCHAR(10) | NO | - | Partition key |
| user_id | VARCHAR(255) | NO | - | User identifier |

### Follow-up System Tables

#### `follow_up_prompts` (Partitioned by affiliate_id)
| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
| id | UUID | NO | - | Unique prompt ID |
| affiliate_id | VARCHAR(10) | NO | - | Partition key |
| conversation_id | UUID | NO | - | Source conversation |
| texter_id | UUID | NO | - | Texter user ID |
| offered | BOOLEAN | NO | - | Whether follow-up was offered |
| name | VARCHAR | YES | - | Texter name |
| consented | BOOLEAN | YES | - | Consent given |
| availability | VARCHAR | YES | - | Availability info |
| language | VARCHAR(10) | YES | - | Preferred language |
| created_at | TIMESTAMP | NO | NOW() | Record creation |
| updated_at | TIMESTAMP | NO | NOW() | Last update |

#### `follow_ups` (Partitioned by affiliate_id)
| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
| id | UUID | NO | - | Unique follow-up ID |
| affiliate_id | VARCHAR(10) | NO | - | Partition key |
| followup_prompt_id | UUID | NO | - | FK to follow_up_prompts |
| texter_id | UUID | NO | - | Texter user ID |
| source_conversation_id | UUID | NO | - | Original conversation |
| scheduled_for | TIMESTAMP | NO | - | Scheduled time |
| context | TEXT | YES | - | Additional context |
| status | VARCHAR | NO | - | Follow-up status |
| created_at | TIMESTAMP | NO | NOW() | Record creation |
| updated_at | TIMESTAMP | NO | NOW() | Last update |

#### `follow_up_attempts` (Partitioned by affiliate_id)
| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
| id | UUID | NO | - | Unique attempt ID |
| affiliate_id | VARCHAR(10) | NO | - | Partition key |
| followup_id | UUID | NO | - | FK to follow_ups |
| conversation_id | UUID | YES | - | Actual conversation (nullable) |
| status | VARCHAR | NO | - | Attempt status |
| notes | TEXT | YES | - | Attempt notes |
| created_at | TIMESTAMP | NO | NOW() | Record creation |
| updated_at | TIMESTAMP | NO | NOW() | Last update |

### OAuth 2.0 System Tables

#### `oauth2_clients` (Partitioned by affiliate_id)
| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
| id | VARCHAR(255) | NO | - | Client ID |
| hashed_secret | BYTEA | YES | - | Hashed client secret |
| redirect_uris | TEXT[] | YES | - | Allowed redirect URIs |
| grant_types | TEXT[] | YES | - | Supported grant types |
| response_types | TEXT[] | YES | - | Supported response types |
| scopes | TEXT[] | YES | - | Allowed scopes |
| audience | TEXT[] | YES | - | Token audience |
| jwt_assertion_secret | BYTEA | YES | - | JWT assertion secret |
| jwt_assertion_alg | VARCHAR(10) | YES | 'HS256' | JWT algorithm |
| public | BOOLEAN | NO | false | Public client flag |
| affiliate_id | VARCHAR(10) | NO | - | Partition key |
| rotated_secret | BYTEA | YES | - | Rotated secret |
| jwt_issuers | TEXT[] | YES | - | Allowed JWT issuers |
| jwt_assertion_public_key | BYTEA | YES | - | ES256 public key |

#### `oauth2_access_tokens` (Partitioned by affiliate_id)
| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
| signature | VARCHAR(1020) | NO | - | Token signature (PK) |
| request_id | VARCHAR(255) | NO | - | Request identifier |
| requested_at | TIMESTAMPTZ | NO | NOW() | Request time |
| client_id | VARCHAR(255) | NO | - | FK to oauth2_clients |
| scopes | TEXT[] | YES | - | Requested scopes |
| granted_scopes | TEXT[] | YES | - | Actually granted scopes |
| form_data | TEXT | YES | - | Form data |
| session_data | BYTEA | YES | - | Session information |
| subject | VARCHAR(255) | YES | - | Token subject |
| active | BOOLEAN | NO | true | Active status |
| requested_audience | TEXT[] | YES | - | Requested audience |
| granted_audience | TEXT[] | YES | - | Granted audience |
| affiliate_id | VARCHAR(10) | NO | - | Partition key |
| revoked_at | TIMESTAMPTZ | YES | - | Revocation time |

#### `oauth2_refresh_tokens` (Partitioned by affiliate_id)
Similar structure to `oauth2_access_tokens` with additional columns:
- `access_token_signature` VARCHAR(1020) - Links to access token
- `revoked_at` TIMESTAMPTZ - Revocation timestamp

#### `oauth2_auth_codes` (Partitioned by affiliate_id)
Similar structure to `oauth2_access_tokens` with:
- `challenge_id` VARCHAR(255) - PKCE challenge ID

#### `oauth2_pkce` (Partitioned by affiliate_id)
Similar structure to `oauth2_access_tokens` with:
- `challenge_id` VARCHAR(255) - PKCE challenge ID

#### `oauth2_jti_blacklist` (Partitioned by affiliate_id)
| Column | Type | Nullable | Default | Description |
|--------|------|----------|---------|-------------|
| jti | VARCHAR(255) | NO | - | JWT ID (PK) |
| expires_at | TIMESTAMPTZ | NO | - | Expiration time |
| affiliate_id | VARCHAR(10) | NO | - | Partition key |

## Architecture Notes

### Multi-tenant Design
- **13 of 14 tables** are partitioned by `affiliate_id`
- **List partitioning strategy**: All partitioned tables use `LIST (affiliate_id)`
- **Automatic partition creation**: Database triggers create new partitions when affiliates are added

### Database Triggers
1. **`after_insert_trigger`** - Creates partitions for all existing tables when new affiliate is added
2. **`partitioned_table_creation_trigger`** - Creates partitions for all existing affiliates when new partitioned table is created

### Key Relationships
1. All partitioned tables → `affiliate(id)` via `affiliate_id`
2. `follow_ups` → `follow_up_prompts(id, affiliate_id)`
3. `follow_up_attempts` → `follow_ups(id, affiliate_id)`
4. `example_messages_tags_map` → `example_messages(id, affiliate_id)` and `example_messages_tags(id, affiliate_id)`
5. All `oauth2_*` tables → `oauth2_clients(id, affiliate_id)`

### Migration Status
- **Atlas CLI managed**: 16 migrations applied
- **Latest migration**: 20250915000000 (ES256 JWT public key support)
- **Migration directory**: `/migrations/`

## Development Environment Access

### Local Database Connection
```bash
# Direct PostgreSQL connection
docker exec -it chimera-pgsql psql -U chimera -d chimera

# Atlas schema inspection
docker compose run --rm tasks atlas schema inspect --env docker

# View all tables
SELECT table_name FROM information_schema.tables 
WHERE table_schema = 'public' AND table_type = 'BASE TABLE' 
ORDER BY table_name;
```

### Partition Information
```sql
-- View partitioned tables
SELECT n.nspname as schema_name, c.relname as table_name, 
       pg_get_partkeydef(c.oid) as partition_key 
FROM pg_partitioned_table p 
JOIN pg_class c ON p.partrelid = c.oid 
JOIN pg_namespace n ON c.relnamespace = n.oid 
ORDER BY c.relname;
```

---

*Generated from live database inspection on September 23, 2025*
