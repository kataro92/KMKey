#!/usr/bin/env bash
# Build a distributable KMKey.app ZIP for GitHub Releases.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${BUILD_DIR:-$ROOT_DIR/build}"
DIST_DIR="${DIST_DIR:-$ROOT_DIR/dist}"
CONFIGURATION="${CONFIGURATION:-Release}"

VERSION="${1:-}"
if [[ -z "$VERSION" ]]; then
  VERSION=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$ROOT_DIR/KMKey/Info.plist" 2>/dev/null || echo "1.0.0")
fi

ARCHIVE_NAME="KMKey-${VERSION}-macos"
STAGE="$DIST_DIR/stage/$ARCHIVE_NAME"
ZIP_PATH="$DIST_DIR/${ARCHIVE_NAME}.zip"

resolve_signing_identity() {
  if [[ -n "${CODE_SIGN_IDENTITY:-}" ]]; then
    echo "$CODE_SIGN_IDENTITY"
    return
  fi
  local id
  id=$(security find-identity -p codesigning 2>/dev/null \
    | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' \
    | head -1)
  if [[ -n "$id" ]]; then
    echo "$id"
    return
  fi
  id=$(security find-identity -p codesigning 2>/dev/null \
    | sed -n 's/.*"\(Apple Development:[^"]*\)".*/\1/p' \
    | head -1)
  if [[ -n "$id" ]]; then
    echo "$id"
    return
  fi
  echo "-"
}

SIGN_IDENTITY="$(resolve_signing_identity)"
echo "==> Version: $VERSION"
echo "==> Signing: $SIGN_IDENTITY"

cd "$ROOT_DIR"
command -v xcodegen >/dev/null || { echo "xcodegen is required (brew install xcodegen)" >&2; exit 1; }

echo "==> Running tests"
swift test --package-path KMKeyEngine

echo "==> Generating Xcode project"
xcodegen generate

echo "==> Building Release"
xcodebuild \
  -project KMKey.xcodeproj \
  -scheme KMKey \
  -configuration "$CONFIGURATION" \
  -derivedDataPath "$BUILD_DIR/DerivedData" \
  CODE_SIGNING_ALLOWED=NO \
  build

PRODUCTS="$BUILD_DIR/DerivedData/Build/Products/$CONFIGURATION"
APP_SRC="$PRODUCTS/KMKey.app"

if [[ ! -d "$APP_SRC" ]]; then
  echo "Missing app: $APP_SRC" >&2
  exit 1
fi

echo "==> Staging release folder"
rm -rf "$DIST_DIR/stage"
mkdir -p "$STAGE"
cp -R "$APP_SRC" "$STAGE/KMKey.app"

echo "==> Codesigning KMKey.app"
codesign --force --deep --options runtime --sign "$SIGN_IDENTITY" "$STAGE/KMKey.app"

# Verify signature (non-fatal for ad-hoc)
codesign --verify --deep --strict "$STAGE/KMKey.app" 2>/dev/null || true

cat > "$STAGE/README.txt" << EOF
KMKey ${VERSION}
===============

Vietnamese Telex for macOS — https://github.com/kataro92/KMKey

Install
-------
1. Drag KMKey.app to /Applications
2. Open KMKey (right-click → Open if macOS blocks it)
3. Allow Accessibility when prompted
4. Control+Shift toggles English ↔ Vietnamese

License: MIT
EOF

cp "$ROOT_DIR/LICENSE" "$STAGE/LICENSE.txt"

echo "==> Creating ZIP"
rm -f "$ZIP_PATH"
mkdir -p "$DIST_DIR"
(
  cd "$DIST_DIR/stage"
  ditto -c -k --sequesterRsrc --keepParent "$ARCHIVE_NAME" "$ZIP_PATH"
)

# Checksums
(
  cd "$DIST_DIR"
  shasum -a 256 "$(basename "$ZIP_PATH")" > "$(basename "$ZIP_PATH").sha256"
)

echo ""
echo "Release package ready:"
echo "  $ZIP_PATH"
echo "  ${ZIP_PATH}.sha256"
ls -lh "$ZIP_PATH"
cat "${ZIP_PATH}.sha256"
