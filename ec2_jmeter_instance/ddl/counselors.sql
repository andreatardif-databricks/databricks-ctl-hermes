-- Counselors Table DDL
-- CDC Test Table for Aurora PostgreSQL

CREATE TABLE IF NOT EXISTS counselors (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    first_name TEXT,
    last_name TEXT,
    specialization TEXT,
    available BOOLEAN
);
