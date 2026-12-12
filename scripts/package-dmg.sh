#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

MODE="${1:---local-test}"
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)"
APP_BUNDLE="$ROOT_DIR/dist/Renggang.app"

if [ ! -d "$APP_BUNDLE" ]; then
    echo "dist/Renggang.app not found. Run ./scripts/build-release.sh first."
    exit 1
fi

STAGING_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGING_DIR"' EXIT

cp -R "$APP_BUNDLE" "$STAGING_DIR/Renggang.app"
ln -s /Applications "$STAGING_DIR/Applications"

if [ "$MODE" = "--local-test" ]; then
    cp "$ROOT_DIR/Resources/Mulai di Sini.txt" "$STAGING_DIR/Mulai di Sini.txt"
    DMG_NAME="Renggang-${VERSION}-arm64-local-test.dmg"
elif [ "$MODE" = "--prepare-notarization" ]; then
    DMG_NAME="Renggang-${VERSION}-arm64-pending-notarization.dmg"
else
    echo "Usage: bash scripts/package-dmg.sh [--local-test|--prepare-notarization]"
    exit 1
fi

DMG_PATH="$ROOT_DIR/dist/$DMG_NAME"
rm -f "$DMG_PATH"

echo "==> Creating ${DMG_PATH}..."
hdiutil create -volname "Renggang" \
    -srcfolder "$STAGING_DIR" \
    -ov -format UDZO \
    "$DMG_PATH"

if [ "$MODE" = "--prepare-notarization" ] && [ -n "${RENGGANG_SIGN_IDENTITY:-}" ]; then
    codesign --force --sign "$RENGGANG_SIGN_IDENTITY" "$DMG_PATH"
fi

echo "✅ DMG created: $DMG_PATH"
