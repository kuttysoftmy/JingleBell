#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="JingleBell"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
ICONSET_DIR="$BUILD_DIR/AppIcon.iconset"

cd "$ROOT_DIR"

echo "Generating bundled WAV audio assets..."
swift "$ROOT_DIR/scripts/generate-sounds.swift" "$ROOT_DIR/Sources/JingleBellCore/Resources/Sounds"

echo "Building $APP_NAME (release arm64)..."
swift build -c release --disable-sandbox --arch arm64
BIN_DIR="$(swift build -c release --disable-sandbox --arch arm64 --show-bin-path)"
BIN_PATH="$BIN_DIR/$APP_NAME"
RES_BUNDLE="$BIN_DIR/JingleBell_JingleBellCore.bundle"

if [[ ! -x "$BIN_PATH" ]]; then
    echo "Error: expected binary at $BIN_PATH" >&2
    exit 1
fi

rm -rf "$APP_BUNDLE" "$ICONSET_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR/Sounds"

cp "$BIN_PATH" "$MACOS_DIR/$APP_NAME"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
printf 'APPL????' > "$CONTENTS_DIR/PkgInfo"

if [[ -d "$RES_BUNDLE" ]]; then
    cp -R "$RES_BUNDLE" "$RESOURCES_DIR/"
fi
cp "$ROOT_DIR/Sources/JingleBellCore/Resources/Sounds/"*.wav "$RESOURCES_DIR/Sounds/"

echo "Generating AppIcon.icns..."
swift "$ROOT_DIR/scripts/generate-icon.swift" "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"
rm -rf "$ICONSET_DIR"

echo "Ad-hoc signing $APP_BUNDLE..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "Built $APP_BUNDLE successfully."
