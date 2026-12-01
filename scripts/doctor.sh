#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND_DIR="$ROOT_DIR/backend"
export PATH="$HOME/.pub-cache/bin:$PATH"

check_cmd() {
  local name="$1"
  if command -v "$name" >/dev/null 2>&1; then
    echo "  [OK] $name ($(command -v "$name"))"
  else
    echo "  [MISSING] $name"
  fi
}

echo "=== 樂齡學堂 Environment Doctor ==="
check_cmd git
check_cmd flutter
check_cmd dart
check_cmd dart_frog
check_cmd docker

if [[ -f "$BACKEND_DIR/.env" ]]; then
  echo "  [OK] backend/.env found"
  DB_HOST=$(grep -E '^DB_HOST=' "$BACKEND_DIR/.env" | tail -n 1 | cut -d'=' -f2- | tr -d '[:space:]"' || true)
  DB_PORT=$(grep -E '^DB_PORT=' "$BACKEND_DIR/.env" | tail -n 1 | cut -d'=' -f2- | tr -d '[:space:]"' || true)
  DB_PORT="${DB_PORT:-3306}"
  if [[ -n "$DB_HOST" ]] && command -v nc >/dev/null 2>&1; then
    if nc -z -w 2 "$DB_HOST" "$DB_PORT" >/dev/null 2>&1; then
      echo "  [OK] MySQL reachable at $DB_HOST:$DB_PORT"
    else
      echo "  [WARN] Cannot reach MySQL at $DB_HOST:$DB_PORT (check Tailscale or run 'make db')"
    fi
  fi
else
  echo "  [MISSING] backend/.env (copy backend/.env.example or ask teammate)"
fi

if [[ -f "$ROOT_DIR/database/.env" ]]; then
  echo "  [OK] database/.env found (for local Docker MySQL)"
else
  echo "  [INFO] database/.env not set (only needed if running local 'make db')"
fi

echo "  [INFO] Current git branch: $(git -C "$ROOT_DIR" rev-parse --abbrev-ref HEAD)"
