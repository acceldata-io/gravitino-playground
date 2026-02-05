#!/usr/bin/env bash
#
# Applies the Gravitino entity-store schema to gravitino-db (safe to re-run; uses IF NOT EXISTS).
# Use this when gravitino-db was already initialized before the schema was mounted (init runs only on empty data dir).
#
# Run from repo root: ./ranger/scripts/apply-gravitino-schema.sh
# Requires: gravitino-db container running
#
set -e

CONTAINER="${GRAVITINO_DB_CONTAINER:-gravitino-db}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SCHEMA_FILE="${REPO_ROOT}/data/gravitino-db/schema-1.1.0-postgresql.sql"

if [ ! -f "$SCHEMA_FILE" ]; then
  echo "Schema file not found: $SCHEMA_FILE"
  exit 1
fi

echo "Applying Gravitino schema from $SCHEMA_FILE to $CONTAINER ..."
cat "$SCHEMA_FILE" | docker exec -i "$CONTAINER" env PGPASSWORD=gravitino psql -U gravitino -d gravitino -q
echo "Done. Verifying with ./ranger/scripts/verify-gravitino-schema.sh ..."
exec "$SCRIPT_DIR/verify-gravitino-schema.sh"
