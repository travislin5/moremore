#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BACKEND_DIR="$ROOT_DIR/backend"
export PATH="$HOME/.pub-cache/bin:/opt/homebrew/bin:/usr/local/bin:$PATH"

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
  if [[ "$IS_MAC" -eq 1 ]]; then
    echo "    -> Run: xcode-select --install"
  fi
fi

# 2. Flutter (includes Dart SDK)
if command -v flutter >/dev/null 2>&1; then
  echo "  [OK] flutter ($(command -v flutter))"
else
  echo "  [MISSING] flutter (includes Dart SDK)"
  if [[ "$IS_MAC" -eq 1 ]] && command -v brew >/dev/null 2>&1; then
    if ask_install "Install Flutter now via Homebrew (brew install --cask flutter)?"; then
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

# 3. Dart
if command -v dart >/dev/null 2>&1; then
  echo "  [OK] dart ($(command -v dart))"
else
  echo "  [MISSING] dart (bundled with Flutter)"
  MISSING_REQUIRED=1
fi

# 4. Dart Frog CLI
if command -v dart_frog >/dev/null 2>&1; then
  echo "  [OK] dart_frog ($(command -v dart_frog))"
else
  echo "  [MISSING] dart_frog CLI"
  if command -v dart >/dev/null 2>&1; then
    if ask_install "Install dart_frog CLI now (dart pub global activate dart_frog_cli)?"; then
      dart pub global activate dart_frog_cli
      echo "  [OK] dart_frog CLI installed!"
      echo "    -> Tip: Add 'export PATH=\"\$HOME/.pub-cache/bin:\$PATH\"' to ~/.zshrc"
    else
      MISSING_REQUIRED=1
      echo "    -> Install later: dart pub global activate dart_frog_cli"
    fi
  else
    MISSING_REQUIRED=1
    echo "    -> Install Flutter/Dart first, then run: dart pub global activate dart_frog_cli"
  fi
fi

# 5. Tailscale (for shared N100 MySQL)
HAS_TAILSCALE=0
if command -v tailscale >/dev/null 2>&1 || [[ -d "/Applications/Tailscale.app" ]]; then
  HAS_TAILSCALE=1
  echo "  [OK] Tailscale installed"
else
  echo "  [MISSING] Tailscale (needed to reach shared N100 MySQL)"
  if [[ "$IS_MAC" -eq 1 ]] && command -v brew >/dev/null 2>&1; then
    if ask_install "Install Tailscale app now via Homebrew (brew install --cask tailscale)?"; then
      brew install --cask tailscale
      echo "  [OK] Tailscale installed! Open Tailscale from Applications and accept the share link."
    else
      echo "    -> Install later: https://tailscale.com/download/mac (or brew install --cask tailscale)"
    fi
  else
    echo "    -> Install Tailscale: https://tailscale.com/download"
  fi
fi

# 6. Docker (optional — only needed for local 'make db')
if command -v docker >/dev/null 2>&1; then
  echo "  [OK] docker ($(command -v docker))"
else
  echo "  [INFO] docker not installed (optional — only needed if running local 'make db')"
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
        echo "    -> Open Tailscale and make sure it is connected (or run 'make db' for local MySQL)."
      else
        echo "    -> Install & connect Tailscale to reach $DB_HOST, or run 'make db' for local MySQL."
      fi
    fi
  fi
else
  MISSING_REQUIRED=1
  echo "  [MISSING] backend/.env"
  echo "    -> Ask your teammate for the shared backend/.env file and place it at:"
  echo "       $BACKEND_DIR/.env"
fi

echo "  [INFO] Current git branch: $(git -C "$ROOT_DIR" rev-parse --abbrev-ref HEAD)"
echo ""
if [[ "$MISSING_REQUIRED" -eq 0 ]]; then
  echo "All set! Run 'make dev' to launch the app."
else
  echo "Finish the item(s) above, then re-run 'make doctor'."
fi
