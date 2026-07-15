#!/usr/bin/env bash
# Notarize a KMKey release ZIP (or .app) for Gatekeeper.
# Prerequisites: Developer ID Application cert + `xcrun notarytool store-credentials`
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PROFILE="${NOTARY_PROFILE:-KMKey-notary}"
INPUT="${1:-}"

if [[ -z "$INPUT" ]]; then
  echo "Usage: $0 <KMKey-x.y.z-macos.zip|/path/to/KMKey.app>" >&2
  exit 1
fi

if [[ ! -e "$INPUT" ]]; then
  echo "Not found: $INPUT" >&2
  exit 1
fi

WORK="$(mktemp -d)"
cleanup() { rm -rf "$WORK"; }
trap cleanup EXIT

APP=""
ZIP_OUT=""

if [[ "$INPUT" == *.zip ]]; then
  echo "==> Unzipping $INPUT"
  ditto -x -k "$INPUT" "$WORK/unpack"
  APP="$(find "$WORK/unpack" -name 'KMKey.app' -type d | head -1)"
  ZIP_OUT="${INPUT%.zip}-notarized.zip"
elif [[ "$INPUT" == *.app || -d "$INPUT" ]]; then
  APP="$INPUT"
  ZIP_OUT="${ROOT_DIR}/dist/KMKey-notarized.zip"
else
  echo "Expected a .zip or .app" >&2
  exit 1
fi

if [[ -z "$APP" || ! -d "$APP" ]]; then
  echo "KMKey.app not found inside archive" >&2
  exit 1
fi

IDENTITY="${CODE_SIGN_IDENTITY:-}"
if [[ -z "$IDENTITY" ]]; then
  IDENTITY=$(security find-identity -p codesigning 2>/dev/null \
    | sed -n 's/.*"\(Developer ID Application:[^"]*\)".*/\1/p' \
    | head -1)
fi
if [[ -z "$IDENTITY" ]]; then
  echo "No Developer ID Application certificate found." >&2
  echo "See docs/PRODUCTION.md" >&2
  exit 1
fi

echo "==> Re-signing with Developer ID: $IDENTITY"
codesign --force --deep --options runtime --sign "$IDENTITY" "$APP"
codesign --verify --deep --strict "$APP"

SUBMIT_ZIP="$WORK/submit.zip"
echo "==> Zipping for notarization"
ditto -c -k --keepParent "$APP" "$SUBMIT_ZIP"

echo "==> Submitting to Apple notary service (profile: $PROFILE)"
xcrun notarytool submit "$SUBMIT_ZIP" --keychain-profile "$PROFILE" --wait

echo "==> Stapling"
xcrun stapler staple "$APP"
xcrun stapler validate "$APP"

echo "==> Writing $ZIP_OUT"
mkdir -p "$(dirname "$ZIP_OUT")"
STAGE="$WORK/stage/KMKey"
mkdir -p "$STAGE"
cp -R "$APP" "$STAGE/KMKey.app"
if [[ -f "$ROOT_DIR/LICENSE" ]]; then
  cp "$ROOT_DIR/LICENSE" "$STAGE/LICENSE.txt"
fi
(
  cd "$WORK/stage"
  ditto -c -k --keepParent "KMKey" "$ZIP_OUT"
)
shasum -a 256 "$ZIP_OUT" | tee "${ZIP_OUT}.sha256"

echo ""
echo "Notarized package ready:"
echo "  $ZIP_OUT"
echo "Verify with: spctl --assess --type execute -vv \"$APP\""
