-- Queue Entries Table DDL
-- CDC Test Table for Aurora PostgreSQL

CREATE TABLE IF NOT EXISTS queue_entries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    caller_id UUID,
    counselor_id UUID,
    position INTEGER,
    status TEXT,
    assign_time TIMESTAMP WITHOUT TIME ZONE,
    CONSTRAINT queue_entries_caller_id_fkey FOREIGN KEY (caller_id) REFERENCES callers(id),
    CONSTRAINT queue_entries_counselor_id_fkey FOREIGN KEY (counselor_id) REFERENCES counselors(id)
);
