#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DB_DIR="$ROOT_DIR/database"

if ! command -v docker >/dev/null 2>&1; then
  echo "Error: Docker is not installed or not in PATH."
  echo "Install Docker Desktop: https://www.docker.com/products/docker-desktop/"
  exit 1
fi

if ! docker info >/dev/null 2>&1; then
  echo "Error: Docker daemon is not running. Please open Docker Desktop first."
  exit 1
fi

if [[ ! -f "$DB_DIR/.env" ]]; then
  echo "Error: Missing $DB_DIR/.env"
  echo "Run: cp .env.example database/.env"
  echo "Then set MYSQL_ROOT_PASSWORD and DB_PASSWORD in database/.env and retry."
  exit 1
fi

echo "Starting local MySQL 8.0 container..."
cd "$DB_DIR"
docker compose up -d
echo "MySQL is running on 127.0.0.1:3306 (stop with: make db-stop)"
