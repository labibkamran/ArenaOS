#!/usr/bin/env bash
# Runs unit + integration tests with coverage (throwaway PostgreSQL via Docker) and prints per-area coverage
set -euo pipefail
cd "$(dirname "$0")"
[ -d node_modules ] || npm ci

CONTAINER=""
if [ -z "${DATABASE_URL:-}" ] && command -v docker >/dev/null 2>&1; then
  CONTAINER="nascon-test-pg-$$"
  docker run -d --rm --name "$CONTAINER" -e POSTGRES_USER=nascon -e POSTGRES_PASSWORD=nascon -e POSTGRES_DB=nascon -p 55432:5432 postgres:16-alpine >/dev/null
  trap 'docker stop "$CONTAINER" >/dev/null 2>&1 || true' EXIT
  for _ in $(seq 1 30); do docker exec "$CONTAINER" pg_isready -U nascon -d nascon >/dev/null 2>&1 && break; sleep 1; done
  sleep 1
  export DATABASE_URL="postgres://nascon:nascon@localhost:55432/nascon"
fi
[ -n "${DATABASE_URL:-}" ] || echo "WARNING: no DATABASE_URL and no Docker; integration tests will be skipped."

export SIGNING_SALT="${SIGNING_SALT:-test-salt}"
export LIVE_SIGNING_SALT="${LIVE_SIGNING_SALT:-test-salt-2}"
npx vitest run --coverage
node scripts/coverageByArea.js
