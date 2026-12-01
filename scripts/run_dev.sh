#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND_DIR="$ROOT_DIR/backend"
APP_DIR="$ROOT_DIR/app"
BACKEND_LOG="/tmp/senior_course_backend.log"
BACKEND_PID=""
STARTED_BACKEND=0

export PATH="$HOME/.pub-cache/bin:$PATH"

cleanup() {
  if [[ "$STARTED_BACKEND" -eq 1 ]]; then
    echo ""
    echo "Stopping backend server..."
    if [[ -n "$BACKEND_PID" ]] && kill -0 "$BACKEND_PID" 2>/dev/null; then
      pkill -P "$BACKEND_PID" 2>/dev/null || true
      kill "$BACKEND_PID" 2>/dev/null || true
    fi
    if command -v lsof >/dev/null 2>&1; then
      PORT_PIDS=$(lsof -iTCP:8080 -sTCP:LISTEN -t 2>/dev/null || true)
      if [[ -n "$PORT_PIDS" ]]; then
        kill $PORT_PIDS 2>/dev/null || true
      fi
    fi
  fi
}
trap cleanup EXIT INT TERM

if ! command -v flutter >/dev/null 2>&1; then
  echo "Error: Flutter is not installed or not in PATH."
  exit 1
fi

if ! command -v dart >/dev/null 2>&1; then
  echo "Error: Dart is not installed or not in PATH."
  exit 1
fi

if ! command -v dart_frog >/dev/null 2>&1; then
  echo "Installing dart_frog_cli..."
  dart pub global activate dart_frog_cli
fi

if [[ ! -f "$BACKEND_DIR/.env" ]]; then
  echo "Error: Missing $BACKEND_DIR/.env"
  echo "Place your shared backend/.env file in backend/ and re-run: make dev"
  exit 1
fi

echo "[1/3] Syncing backend dependencies..."
(cd "$BACKEND_DIR" && dart pub get >/dev/null)

echo "[2/3] Syncing Flutter dependencies..."
(cd "$APP_DIR" && flutter pub get >/dev/null)

if command -v lsof >/dev/null 2>&1 && lsof -iTCP:8080 -sTCP:LISTEN -t >/dev/null 2>&1; then
  echo "[3/3] Port 8080 already listening — reusing running backend."
else
  echo "[3/3] Starting Dart Frog backend on http://localhost:8080 ..."
  : > "$BACKEND_LOG"
  STARTED_BACKEND=1
  # Allocate a pseudo-TTY via `script` so dart_frog dev's stdin.echoMode check succeeds in background.
  if [[ "$(uname -s)" == "Darwin" ]]; then
    (cd "$BACKEND_DIR" && sleep 86400 | script -q /dev/null dart_frog dev >"$BACKEND_LOG" 2>&1) &
  else
    (cd "$BACKEND_DIR" && sleep 86400 | script -q -c "dart_frog dev" /dev/null >"$BACKEND_LOG" 2>&1) &
  fi
  BACKEND_PID=$!

  READY=0
  for _ in $(seq 1 30); do
    if ! kill -0 "$BACKEND_PID" 2>/dev/null; then
      echo "Backend exited unexpectedly. Recent logs ($BACKEND_LOG):"
      tail -n 25 "$BACKEND_LOG" || true
      exit 1
    fi
    if curl -fsS http://localhost:8080/api/v1/courses >/dev/null 2>&1; then
      READY=1
      break
    fi
    sleep 1
  done

  if [[ "$READY" -eq 1 ]]; then
    echo "Backend is live! (Logs: $BACKEND_LOG)"
  else
    echo "Backend still warming up. Recent logs ($BACKEND_LOG):"
    tail -n 15 "$BACKEND_LOG" || true
  fi
fi

echo ""
echo "Launching Flutter Web on http://localhost:3000 ..."
echo "Tip: Press 'R' (Shift+R) for hot restart, 'q' to stop both frontend & backend."
echo ""
cd "$APP_DIR"
flutter run -d chrome --web-port 3000
