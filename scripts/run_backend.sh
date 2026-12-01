#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND_DIR="$ROOT_DIR/backend"
export PATH="$HOME/.pub-cache/bin:$PATH"

if ! command -v dart >/dev/null 2>&1; then
  echo "Error: Dart SDK is not installed or not in PATH."
  exit 1
fi

if ! command -v dart_frog >/dev/null 2>&1; then
  echo "Installing dart_frog_cli..."
  dart pub global activate dart_frog_cli
fi

if [[ ! -f "$BACKEND_DIR/.env" ]]; then
  echo "Error: Missing $BACKEND_DIR/.env"
  echo "Copy backend/.env.example (or paste the shared .env from your teammate) and retry."
  exit 1
fi

DB_HOST=$(grep -E '^DB_HOST=' "$BACKEND_DIR/.env" | tail -n 1 | cut -d'=' -f2- | tr -d '[:space:]"' || true)
DB_PORT=$(grep -E '^DB_PORT=' "$BACKEND_DIR/.env" | tail -n 1 | cut -d'=' -f2- | tr -d '[:space:]"' || true)
DB_PORT="${DB_PORT:-3306}"

if [[ -n "$DB_HOST" ]] && command -v nc >/dev/null 2>&1; then
  if ! nc -z -w 2 "$DB_HOST" "$DB_PORT" >/dev/null 2>&1; then
    echo "Warning: Cannot reach MySQL at $DB_HOST:$DB_PORT (check Tailscale or local Docker)."
  else
    echo "Database reachable at $DB_HOST:$DB_PORT"
  fi
fi

echo "Syncing backend dependencies..."
cd "$BACKEND_DIR"
dart pub get

echo "Starting Dart Frog API on http://localhost:8080 ..."
dart_frog dev
