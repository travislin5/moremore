#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND_DIR="$ROOT_DIR/backend"
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

if [[ -d "/opt/homebrew/opt/openjdk@21/bin" ]]; then
  export JAVA_HOME="/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home"
  export PATH="/opt/homebrew/opt/openjdk@21/bin:$PATH"
elif [[ -d "/usr/local/opt/openjdk@21/bin" ]]; then
  export JAVA_HOME="/usr/local/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home"
  export PATH="/usr/local/opt/openjdk@21/bin:$PATH"
elif [[ -x "/usr/libexec/java_home" ]] && /usr/libexec/java_home -v 21 >/dev/null 2>&1; then
  export JAVA_HOME="$(/usr/libexec/java_home -v 21)"
  export PATH="$JAVA_HOME/bin:$PATH"
fi

IS_MAC=0
[[ "$(uname -s)" == "Darwin" ]] && IS_MAC=1

INTERACTIVE=0
[[ -t 0 ]] && INTERACTIVE=1

MISSING_REQUIRED=0

ask_install() {
  local prompt="$1"
  if [[ "$INTERACTIVE" -ne 1 ]]; then
    return 1
  fi
  read -r -p "    -> $prompt [y/N] " reply
  [[ "$reply" =~ ^[Yy]$ ]]
}

echo "=== 樂齡學堂 Environment Doctor ==="

# 1. Git
if command -v git >/dev/null 2>&1; then
  echo "  [OK] git ($(command -v git))"
else
  echo "  [MISSING] git"
  MISSING_REQUIRED=1
  [[ "$IS_MAC" -eq 1 ]] && echo "    -> Run: xcode-select --install"
fi

# 2. Flutter
if command -v flutter >/dev/null 2>&1; then
  echo "  [OK] flutter ($(command -v flutter))"
else
  echo "  [MISSING] flutter"
  if [[ "$IS_MAC" -eq 1 ]] && command -v brew >/dev/null 2>&1; then
    if ask_install "Install Flutter via Homebrew (brew install --cask flutter)?"; then
      brew install --cask flutter
      echo "  [OK] Flutter installed!"
    else
      MISSING_REQUIRED=1
      echo "    -> Install later: brew install --cask flutter"
    fi
  else
    MISSING_REQUIRED=1
    echo "    -> Install Flutter: https://docs.flutter.dev/get-started/install"
  fi
fi

# 3. Java 21 JDK
if java -version >/dev/null 2>&1; then
  JAVA_VER=$(java -version 2>&1 | head -n 1)
  echo "  [OK] java ($JAVA_VER)"
else
  echo "  [MISSING] Java 21 JDK (required for Spring Boot backend)"
  if [[ "$IS_MAC" -eq 1 ]] && command -v brew >/dev/null 2>&1; then
    if ask_install "Install Temurin Java 21 binary via Homebrew (brew install --cask temurin@21)?"; then
      brew install --cask temurin@21
      echo "  [OK] Temurin Java 21 installed!"
    else
      MISSING_REQUIRED=1
      echo "    -> Install later: brew install --cask temurin@21"
    fi
  else
    MISSING_REQUIRED=1
    echo "    -> Install Java 21 JDK: https://adoptium.net/"
  fi
fi

# 4. Maven
if command -v mvn >/dev/null 2>&1; then
  echo "  [OK] mvn ($(command -v mvn))"
else
  echo "  [MISSING] Maven (mvn, required for Spring Boot backend)"
  if [[ "$IS_MAC" -eq 1 ]] && command -v brew >/dev/null 2>&1; then
    if ask_install "Install Maven via Homebrew (brew install --ignore-dependencies maven)?"; then
      brew install --ignore-dependencies maven
      echo "  [OK] Maven installed!"
    else
      MISSING_REQUIRED=1
      echo "    -> Install later: brew install --ignore-dependencies maven"
    fi
  else
    MISSING_REQUIRED=1
    echo "    -> Install Maven: https://maven.apache.org/install.html"
  fi
fi

# 5. Tailscale
HAS_TAILSCALE=0
if command -v tailscale >/dev/null 2>&1 || [[ -d "/Applications/Tailscale.app" ]]; then
  HAS_TAILSCALE=1
  echo "  [OK] Tailscale installed"
else
  echo "  [MISSING] Tailscale (needed to reach shared N100 MySQL)"
  if [[ "$IS_MAC" -eq 1 ]] && command -v brew >/dev/null 2>&1; then
    if ask_install "Install Tailscale via Homebrew (brew install --cask tailscale)?"; then
      brew install --cask tailscale
      echo "  [OK] Tailscale installed! Open Tailscale from Applications."
    else
      echo "    -> Install later: https://tailscale.com/download/mac"
    fi
  else
    echo "    -> Install Tailscale: https://tailscale.com/download"
  fi
fi

# 6. Docker (optional)
if command -v docker >/dev/null 2>&1; then
  echo "  [OK] docker ($(command -v docker))"
else
  echo "  [INFO] docker not installed (optional — only needed for local 'make db')"
fi

# 7. backend/.env + DB reachability
if [[ -f "$BACKEND_DIR/.env" ]]; then
  echo "  [OK] backend/.env found"
  DB_HOST=$(grep -E '^DB_HOST=' "$BACKEND_DIR/.env" | tail -n 1 | cut -d'=' -f2- | tr -d '[:space:]"' || true)
  DB_PORT=$(grep -E '^DB_PORT=' "$BACKEND_DIR/.env" | tail -n 1 | cut -d'=' -f2- | tr -d '[:space:]"' || true)
  DB_PORT="${DB_PORT:-3306}"
  if [[ -n "$DB_HOST" ]] && command -v nc >/dev/null 2>&1; then
    if nc -z -w 2 "$DB_HOST" "$DB_PORT" >/dev/null 2>&1; then
      echo "  [OK] MySQL reachable at $DB_HOST:$DB_PORT"
    else
      MISSING_REQUIRED=1
      echo "  [WARN] Cannot reach MySQL at $DB_HOST:$DB_PORT"
      if [[ "$HAS_TAILSCALE" -eq 1 ]]; then
        echo "    -> Open Tailscale and connect (or run 'make db' for local MySQL)."
      else
        echo "    -> Install & connect Tailscale, or run 'make db' for local MySQL."
      fi
    fi
  fi
else
  MISSING_REQUIRED=1
  echo "  [MISSING] backend/.env"
  echo "    -> Place shared backend/.env at $BACKEND_DIR/.env"
fi

echo "  [INFO] Current git branch: $(git -C "$ROOT_DIR" rev-parse --abbrev-ref HEAD)"
echo ""
if [[ "$MISSING_REQUIRED" -eq 0 ]]; then
  echo "All set! Run 'make dev' to launch the app."
else
  echo "Finish the item(s) above, then re-run 'make doctor'."
fi
