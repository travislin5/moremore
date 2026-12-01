#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_DIR="$ROOT_DIR/app"

if ! command -v flutter >/dev/null 2>&1; then
  echo "Error: Flutter is not installed or not in PATH."
  echo "Install: https://docs.flutter.dev/get-started/install"
  exit 1
fi

echo "Syncing Flutter dependencies..."
cd "$APP_DIR"
flutter pub get

echo "Starting Flutter Web on http://localhost:3000 ..."
flutter run -d chrome --web-port 3000
