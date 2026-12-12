#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

echo "==> Building Renggang (release, arm64)…"
# shellcheck disable=SC2086
swift build -c release --arch arm64 ${SWIFT_BUILD_FLAGS:-}

# shellcheck disable=SC2086
BIN_PATH="$(swift build -c release --arch arm64 ${SWIFT_BUILD_FLAGS:-} --show-bin-path)/Renggang"
APP_BUNDLE="$ROOT_DIR/dist/Renggang.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"

echo "==> Assembling ${APP_BUNDLE}..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$BIN_PATH" "$MACOS_DIR/Renggang"
chmod +x "$MACOS_DIR/Renggang"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS/Info.plist"

if [ -f "$ROOT_DIR/Resources/AppIcon.icns" ]; then
    cp "$ROOT_DIR/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

# Copy SwiftPM resource bundles if present
BIN_DIR="$(dirname "$BIN_PATH")"
for bundle in "$BIN_DIR"/*.bundle; do
    if [ -e "$bundle" ]; then
        cp -R "$bundle" "$RESOURCES_DIR/"
    fi
done

SIGN_IDENTITY="${RENGGANG_SIGN_IDENTITY:--}"
echo "==> Code signing with identity: ${SIGN_IDENTITY}..."
codesign --force --deep --options runtime \
    --entitlements "$ROOT_DIR/Resources/Renggang.entitlements" \
    --sign "$SIGN_IDENTITY" \
    "$APP_BUNDLE"

echo "==> Verifying signature…"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "✅ Build complete: $APP_BUNDLE"
