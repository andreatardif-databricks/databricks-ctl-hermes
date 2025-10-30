-- Callers Table DDL
-- CDC Test Table for Aurora PostgreSQL

CREATE TABLE IF NOT EXISTS callers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    first_name TEXT,
    last_name TEXT,
    phone TEXT,
    crisis_type TEXT,
    status TEXT,
    enqueue_time TIMESTAMP WITHOUT TIME ZONE
);
