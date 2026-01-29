#!/bin/bash
# Start FAST CDC test using psql (5 second interval for demo impact)
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
exec "$SCRIPT_DIR/start-psql-test.sh" 5
