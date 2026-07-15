#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-$ROOT_DIR/build}"
CONFIGURATION="${CONFIGURATION:-Release}"

# Prefer a real signing identity so Accessibility grants survive rebuilds.
# Ad-hoc signing pins TCC to cdhash — every rebuild breaks Accessibility.
resolve_signing_identity() {
  if [[ -n "${CODE_SIGN_IDENTITY:-}" ]]; then
    echo "$CODE_SIGN_IDENTITY"
    return
  fi

  # Prefer Apple Development (stable cert leaf in TCC csreq)
  local id
  id=$(security find-identity -p codesigning 2>/dev/null \
    | sed -n 's/.*"\(Apple Development:[^"]*\)".*/\1/p' \
    | head -1)
  if [[ -n "$id" ]]; then
    echo "$id"
    return
  fi

  id=$(security find-identity -p codesigning 2>/dev/null \
    | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' \
    | head -1)
  if [[ -n "$id" ]]; then
    echo "$id"
    return
  fi

  echo "-"
}

SIGN_IDENTITY="$(resolve_signing_identity)"
echo "Signing identity: $SIGN_IDENTITY"
if [[ "$SIGN_IDENTITY" == "-" ]]; then
  echo "WARNING: ad-hoc signing — Accessibility will reset after every rebuild."
  echo "         Create an Apple Development cert in Xcode, or a local Code Signing cert."
fi

echo "Building KMKey ($CONFIGURATION)..."
cd "$ROOT_DIR"
xcodegen generate
xcodebuild \
  -project KMKey.xcodeproj \
  -scheme KMKey \
  -configuration "$CONFIGURATION" \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  CODE_SIGNING_ALLOWED=NO \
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

echo "Codesigning products with: $SIGN_IDENTITY"
codesign --force --deep --sign "$SIGN_IDENTITY" "$INPUT_METHOD_SRC"
codesign --force --deep --sign "$SIGN_IDENTITY" "$MENU_APP_SRC"

echo "Installing input method to $INPUT_METHOD_DEST"
mkdir -p "$HOME/Library/Input Methods"
rm -rf "$INPUT_METHOD_DEST"
cp -R "$INPUT_METHOD_SRC" "$INPUT_METHOD_DEST"
codesign --force --deep --sign "$SIGN_IDENTITY" "$INPUT_METHOD_DEST"

echo "Installing menu bar app to $MENU_APP_DEST"
pkill -x KMKey 2>/dev/null || true
rm -rf "$MENU_APP_DEST"
cp -R "$MENU_APP_SRC" "$MENU_APP_DEST"
codesign --force --deep --sign "$SIGN_IDENTITY" "$MENU_APP_DEST"

echo ""
echo "Installed and signed with: $SIGN_IDENTITY"
echo ""
echo "IMPORTANT (one-time after switching to stable signing):"
echo "  1. System Settings → Privacy & Security → Accessibility"
echo "  2. Remove any old KMKey entry"
echo "  3. Launch KMKey, then enable it when prompted"
echo "  4. Control+Shift toggles EN/VI"
echo ""
open "$MENU_APP_DEST"
