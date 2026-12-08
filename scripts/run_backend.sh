#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND_DIR="$ROOT_DIR/backend"

# Auto-detect Java 21 JDK on Mac (Temurin / Adoptium / Homebrew OpenJDK)
if [[ -x "/usr/libexec/java_home" ]] && /usr/libexec/java_home -v 21 >/dev/null 2>&1; then
  export JAVA_HOME="$(/usr/libexec/java_home -v 21)"
  export PATH="$JAVA_HOME/bin:$PATH"
elif [[ -d "/opt/homebrew/opt/openjdk@21/bin" ]]; then
  export JAVA_HOME="/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home"
  export PATH="/opt/homebrew/opt/openjdk@21/bin:$PATH"
elif [[ -d "/usr/local/opt/openjdk@21/bin" ]]; then
  export JAVA_HOME="/usr/local/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home"
  export PATH="/usr/local/opt/openjdk@21/bin:$PATH"
fi

if ! java -version >/dev/null 2>&1; then
  echo "Error: Java 21 JDK is not installed."
  echo "Run: brew install --cask temurin@21"
  exit 1
fi

if ! command -v mvn >/dev/null 2>&1; then
  echo "Error: Maven (mvn) is not installed."
  echo "Run: brew install --ignore-dependencies maven"
  exit 1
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

echo "Starting Spring Boot API on http://localhost:8080 ..."
cd "$BACKEND_DIR"
mvn spring-boot:run
