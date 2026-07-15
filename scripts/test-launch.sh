#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

pkill -x KMKey 2>/dev/null || true
pkill -x KMKeyInputMethod 2>/dev/null || true

echo "Building and installing..."
"$ROOT_DIR/scripts/install.sh"

echo "Removing any previous install to simulate first launch..."
rm -rf "$HOME/Library/Input Methods/KMKeyInputMethod.inputmethod"

echo "Launching KMKey..."
open /Applications/KMKey.app
sleep 4

if ! pgrep -x KMKey >/dev/null; then
  echo "FAIL: KMKey is not running"
  exit 1
fi
echo "OK: KMKey is running"

if [[ ! -d "$HOME/Library/Input Methods/KMKeyInputMethod.inputmethod" ]]; then
  echo "FAIL: input method was not installed to ~/Library/Input Methods"
  exit 1
fi
echo "OK: input method installed"

if [[ ! -x "$HOME/Library/Input Methods/KMKeyInputMethod.inputmethod/Contents/MacOS/KMKeyInputMethod" ]]; then
  echo "FAIL: input method executable missing"
  exit 1
fi
echo "OK: input method executable present"

echo "All launch checks passed."
