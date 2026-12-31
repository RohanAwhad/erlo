#!/usr/bin/env bash
set -euo pipefail

# Builds a distributable Erlo release: dist/Erlo-<version>.dmg
#
# The app in the DMG is signed but NOT notarized, so macOS quarantines it
# after download. Friends clear the flag once with:
#   xattr -dr com.apple.quarantine /Applications/Erlo.app
# The release notes include this and the right-click fallback.
#
# Version comes from ERLO_VERSION (default: 0.8.0); the bundle build number
# comes from ERLO_BUILD (default: 11) and must stay numeric.

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Erlo"
# legacy-identifiers:start
# Retained bundle identifier shared with earlier installs so macOS keeps TCC grants.
APP_BUNDLE_ID="com.echo.app"
# legacy-identifiers:end
VERSION="${ERLO_VERSION:-0.8.0}"
BUILD="${ERLO_BUILD:-11}"
DIST_DIR="$ROOT_DIR/dist"
APP_DIR="$DIST_DIR/${APP_NAME}.app"
STAGING_DIR="$DIST_DIR/dmg-staging"
DMG_PATH="$DIST_DIR/${APP_NAME}-${VERSION}.dmg"

if ! command -v swift >/dev/null 2>&1; then
  echo "swift not found in PATH"
  exit 1
fi

echo "Building release binary (arm64)..."
swift build -c release --arch arm64 --package-path "$ROOT_DIR"

BUILD_OUTPUT_PATH="$ROOT_DIR/.build/release/Erlo"
if [ ! -f "$BUILD_OUTPUT_PATH" ]; then
  echo "Expected build output not found: $BUILD_OUTPUT_PATH"
  exit 1
fi

echo "Assembling $APP_DIR (version $VERSION)"
rm -rf "$APP_DIR" "$STAGING_DIR" "$DMG_PATH"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$BUILD_OUTPUT_PATH" "$APP_DIR/Contents/MacOS/$APP_NAME"
chmod +x "$APP_DIR/Contents/MacOS/$APP_NAME"
cp "$ROOT_DIR/Sources/erlo/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"

cat > "$APP_DIR/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDisplayName</key>
  <string>${APP_NAME}</string>
  <key>CFBundleExecutable</key>
  <string>${APP_NAME}</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>${APP_BUNDLE_ID}</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${APP_NAME}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${VERSION}</string>
  <key>CFBundleVersion</key>
  <string>${BUILD}</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>NSMicrophoneUsageDescription</key>
  <string>Erlo needs microphone access for hold-to-talk transcription.</string>
  <key>NSServices</key>
  <array>
    <dict>
      <key>NSMenuItem</key>
      <dict>
        <key>default</key>
        <string>Speak with Erlo</string>
      </dict>
      <key>NSMessage</key>
      <string>speakSelection</string>
      <key>NSPortName</key>
      <string>${APP_NAME}</string>
      <key>NSSendTypes</key>
      <array>
        <string>NSStringPboardType</string>
        <string>public.utf8-plain-text</string>
      </array>
    </dict>
  </array>
</dict>
</plist>
EOF

# Same signing policy as install_app.sh: a certificate keeps the TCC identity
# stable (bundle id + certificate) instead of cdhash-bound ad-hoc signing.
SIGNING_IDENTITY="${ERLO_SIGNING_IDENTITY:-}"
if [ -z "$SIGNING_IDENTITY" ]; then
  SIGNING_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null \
    | grep -m1 'Apple Development' \
    | sed -E 's/^[^"]*"(.*)"$/\1/' || true)"
fi

if [ -n "$SIGNING_IDENTITY" ]; then
  echo "Signing with identity: $SIGNING_IDENTITY"
  codesign --force --deep --sign "$SIGNING_IDENTITY" --identifier "$APP_BUNDLE_ID" "$APP_DIR"
else
  echo "No code-signing identity found; falling back to ad-hoc signing."
  echo "NOTE: ad-hoc builds make every permission grant re-required on reinstall."
  codesign --force --deep --sign - --identifier "$APP_BUNDLE_ID" "$APP_DIR"
fi

codesign --verify --deep --strict "$APP_DIR"
echo "Signature verified."

echo "Creating DMG..."
mkdir -p "$STAGING_DIR"
cp -R "$APP_DIR" "$STAGING_DIR/"
ln -s /Applications "$STAGING_DIR/Applications"

hdiutil create \
  -volname "${APP_NAME} ${VERSION}" \
  -srcfolder "$STAGING_DIR" \
  -ov -format UDZO \
  "$DMG_PATH"

rm -rf "$STAGING_DIR"

echo
echo "Release artifact: $DMG_PATH"
shasum -a 256 "$DMG_PATH"
echo
echo "Friends install with:"
echo "  1. Open the DMG, drag Erlo to Applications."
echo "  2. xattr -dr com.apple.quarantine /Applications/Erlo.app"
echo "     (not notarized; this is expected)"
echo "  3. Launch Erlo and grant Microphone + Accessibility + Input Monitoring, then relaunch."
