#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
APP_NAME="NiuniuMusic"
BUILD_DIR="$ROOT/build"
APP_DIR="$BUILD_DIR/Payload/$APP_NAME.app"
rm -rf "$BUILD_DIR"
mkdir -p "$APP_DIR"
SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
echo "SDK=$SDK"
xcrun --sdk iphoneos swiftc \
  -target arm64-apple-ios16.0 \
  -sdk "$SDK" \
  -O -whole-module-optimization \
  -framework UIKit -framework WebKit -framework AVFoundation -framework MediaPlayer \
  Sources/main.swift Sources/AppDelegate.swift Sources/WebViewController.swift \
  -o "$APP_DIR/$APP_NAME"
cp Info.plist "$APP_DIR/Info.plist"
cp Resources/AppIcon60x60@2x.png Resources/AppIcon60x60@3x.png "$APP_DIR/"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${BUILD_NUMBER:-1}" "$APP_DIR/Info.plist"
if [ -n "${VERSION_NAME:-}" ]; then /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION_NAME" "$APP_DIR/Info.plist"; fi
cat > "$BUILD_DIR/entitlements.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>get-task-allow</key><true/>
  <key>com.apple.security.app-sandbox</key><false/>
</dict></plist>
PLIST
codesign --force --sign - --entitlements "$BUILD_DIR/entitlements.plist" --timestamp=none "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"
cd "$BUILD_DIR"
mkdir -p dist
zip -qry "dist/${APP_NAME}.ipa" Payload
shasum -a 256 "dist/${APP_NAME}.ipa" | tee "dist/${APP_NAME}.sha256"
ls -lh "dist/${APP_NAME}.ipa"
