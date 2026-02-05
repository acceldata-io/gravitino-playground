#!/usr/bin/env bash
#
# Verifies that the Gravitino entity-store schema was applied to gravitino-db.
# Run from repo root: ./ranger/scripts/verify-gravitino-schema.sh
# Requires: gravitino-db container running (e.g. docker compose -f ranger/docker-compose.yml up -d gravitino-db)
#
# To list Gravitino tables manually:
#   docker exec gravitino-db env PGPASSWORD=gravitino psql -U gravitino -d gravitino -c "\dt"
#   docker exec gravitino-db env PGPASSWORD=gravitino psql -U gravitino -d gravitino -c "SELECT tablename FROM pg_tables WHERE schemaname = 'public' ORDER BY tablename;"
#
set -e

CONTAINER="${GRAVITINO_DB_CONTAINER:-gravitino-db}"

count=$(docker exec "$CONTAINER" env PGPASSWORD=gravitino psql -U gravitino -d gravitino -t -A -c "
  SELECT COUNT(*) FROM information_schema.tables
  WHERE table_schema = 'public'
    AND table_name IN ('metalake_meta', 'catalog_meta', 'schema_meta', 'table_meta');
" 2>/dev/null | tr -d '\r\n' || echo "0")

if [ "${count:-0}" -ge 4 ]; then
  echo "OK: Gravitino schema is present (found 4+ entity-store tables)."
  exit 0
else
  echo "FAIL: Expected at least 4 Gravitino tables (metalake_meta, catalog_meta, schema_meta, table_meta), found: ${count:-0}."
  echo "If gravitino-db was started before the schema was mounted, run: ./ranger/scripts/apply-gravitino-schema.sh"
  exit 1
fi
