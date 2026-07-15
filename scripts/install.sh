#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-$ROOT_DIR/build}"
CONFIGURATION="${CONFIGURATION:-Release}"

echo "Building KMKey ($CONFIGURATION)..."
cd "$ROOT_DIR"
xcodegen generate
xcodebuild \
  -project KMKey.xcodeproj \
  -scheme KMKey \
  -configuration "$CONFIGURATION" \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  build

PRODUCTS="$BUILD_DIR/DerivedData/Build/Products/$CONFIGURATION"
INPUT_METHOD_SRC="$PRODUCTS/KMKeyInputMethod.inputmethod"
MENU_APP_SRC="$PRODUCTS/KMKey.app"
INPUT_METHOD_DEST="$HOME/Library/Input Methods/KMKeyInputMethod.inputmethod"
MENU_APP_DEST="/Applications/KMKey.app"

if [[ ! -d "$INPUT_METHOD_SRC" ]]; then
  echo "Missing input method bundle: $INPUT_METHOD_SRC" >&2
  exit 1
fi

if [[ ! -d "$MENU_APP_SRC" ]]; then
  echo "Missing menu bar app: $MENU_APP_SRC" >&2
  exit 1
fi

echo "Installing input method to $INPUT_METHOD_DEST"
mkdir -p "$HOME/Library/Input Methods"
rm -rf "$INPUT_METHOD_DEST"
cp -R "$INPUT_METHOD_SRC" "$INPUT_METHOD_DEST"

echo "Installing menu bar app to $MENU_APP_DEST"
rm -rf "$MENU_APP_DEST"
cp -R "$MENU_APP_SRC" "$MENU_APP_DEST"

echo ""
echo "Installed."
echo "1. Open System Settings -> Keyboard -> Input Sources -> Add -> KMKey"
echo "2. Launch KMKey from Applications (menu bar icon)"
echo "3. Press Control+Shift to toggle EN / VI"
