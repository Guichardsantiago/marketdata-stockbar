#!/usr/bin/env bash
#
# Build a release binary and wrap it in a proper macOS .app bundle.
# The bundle is an agent (LSUIElement) — no Dock icon, just the 📈 menu-bar item.
#
set -euo pipefail

APP_NAME="MarketData Stockbar"      # user-visible name / .app folder
EXECUTABLE="MarketDataStockbar"     # SwiftPM product / binary name
BUNDLE_ID="app.marketdata.stockbar"
VERSION="1.0"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="$ROOT/$APP_NAME.app"
CONTENTS="$APP_DIR/Contents"

echo "==> Building release binary…"
swift build -c release

echo "==> Assembling $APP_NAME.app…"
rm -rf "$APP_DIR"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources"
cp "$ROOT/.build/release/$EXECUTABLE" "$CONTENTS/MacOS/$EXECUTABLE"

cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>                  <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>           <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>            <string>${BUNDLE_ID}</string>
    <key>CFBundleExecutable</key>            <string>${EXECUTABLE}</string>
    <key>CFBundleVersion</key>               <string>${VERSION}</string>
    <key>CFBundleShortVersionString</key>    <string>${VERSION}</string>
    <key>CFBundlePackageType</key>           <string>APPL</string>
    <key>CFBundleInfoDictionaryVersion</key> <string>6.0</string>
    <key>LSMinimumSystemVersion</key>        <string>11.0</string>
    <key>LSUIElement</key>                   <true/>
    <key>NSHighResolutionCapable</key>       <true/>
    <key>NSPrincipalClass</key>              <string>NSApplication</string>
</dict>
</plist>
PLIST

printf 'APPL????' > "$CONTENTS/PkgInfo"

echo "==> Code signing (ad-hoc)…"
codesign --force --sign - "$APP_DIR" || echo "    warning: codesign failed (app will still run)"

echo "==> Done: $APP_DIR"
