#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND_DIR="$ROOT_DIR/backend"
APP_DIR="$ROOT_DIR/app"
BACKEND_LOG="/tmp/senior_course_backend.log"
BACKEND_PID=""
STARTED_BACKEND=0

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

cleanup() {
  if [[ "$STARTED_BACKEND" -eq 1 ]]; then
    echo ""
    echo "Stopping Spring Boot backend..."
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

if ! java -version >/dev/null 2>&1; then
  echo "Error: Java 21 JDK is not installed. Run: brew install openjdk@21"
  exit 1
fi

if ! command -v mvn >/dev/null 2>&1; then
  echo "Error: Maven (mvn) is not installed. Run: brew install maven"
  exit 1
fi

if [[ ! -f "$BACKEND_DIR/.env" ]]; then
  echo "Error: Missing $BACKEND_DIR/.env"
  echo "Place your shared backend/.env file in backend/ and re-run: make dev"
  exit 1
fi

echo "[1/2] Syncing Flutter dependencies..."
(cd "$APP_DIR" && flutter pub get >/dev/null)

if command -v lsof >/dev/null 2>&1 && lsof -iTCP:8080 -sTCP:LISTEN -t >/dev/null 2>&1; then
  echo "[2/2] Port 8080 already listening — reusing running backend."
else
  echo "[2/2] Starting Spring Boot backend on http://localhost:8080 ..."
  : > "$BACKEND_LOG"
  STARTED_BACKEND=1
  (cd "$BACKEND_DIR" && mvn -q spring-boot:run >"$BACKEND_LOG" 2>&1) &
  BACKEND_PID=$!

  READY=0
  for _ in $(seq 1 60); do
    if ! kill -0 "$BACKEND_PID" 2>/dev/null; then
      echo "Spring Boot exited unexpectedly. Recent logs ($BACKEND_LOG):"
      tail -n 30 "$BACKEND_LOG" || true
      exit 1
    fi
    if curl -fsS http://localhost:8080/api/v1/health >/dev/null 2>&1; then
      READY=1
      break
    fi
    sleep 1
  done

  if [[ "$READY" -eq 1 ]]; then
    echo "Spring Boot API is live! (Logs: $BACKEND_LOG)"
  else
    echo "Backend still warming up (first Maven run downloads dependencies). Recent logs ($BACKEND_LOG):"
    tail -n 20 "$BACKEND_LOG" || true
  fi
fi

echo ""
echo "Launching Flutter Web on http://localhost:3000 ..."
echo "Tip: Press 'R' (Shift+R) for hot restart, 'q' to stop both frontend & backend."
echo ""
cd "$APP_DIR"
flutter run -d chrome --web-port 3000
