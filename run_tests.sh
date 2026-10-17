#!/usr/bin/env bash
# Installs backend dependencies if needed and runs the unit tests with coverage
set -euo pipefail
cd "$(dirname "$0")"
[ -d node_modules ] || npm ci
npx vitest run --coverage
