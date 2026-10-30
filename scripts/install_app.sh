#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Echo"
APP_DIR="$HOME/Applications/${APP_NAME}.app"
APP_EXECUTABLE_NAME="${APP_NAME}"
APP_BUNDLE_ID="com.echo.app"
CONFIG_DIR="$HOME/Library/Application Support/Echo"
CONFIG_FILE="$CONFIG_DIR/config.json"
LAUNCH_AGENT_DIR="$HOME/Library/LaunchAgents"
LAUNCH_AGENT_PLIST="$LAUNCH_AGENT_DIR/${APP_BUNDLE_ID}.plist"

# Write stdin to a target path atomically (mktemp in the same directory + rename)
# so a running Echo never observes a half-written config or launch agent. Mode
# defaults to 644; pass 600 for secrets like config.json.
write_atomic() {
  local target="$1"
  local mode="${2:-644}"
  local tmp
  mkdir -p "$(dirname "$target")"
  tmp="$(mktemp "${target}.XXXXXX")"
  if ! cat > "$tmp" || ! chmod "$mode" "$tmp"; then
    rm -f "$tmp"
    return 1
  fi
  mv -f "$tmp" "$target"
}

if ! command -v swift >/dev/null 2>&1; then
  echo "swift not found in PATH"
  exit 1
fi

echo "Building release binary..."
swift build -c release --package-path "$ROOT_DIR"

BUILD_OUTPUT_PATH="$ROOT_DIR/.build/release/Echo"
if [ ! -f "$BUILD_OUTPUT_PATH" ]; then
  echo "Expected build output not found: $BUILD_OUTPUT_PATH"
  exit 1
fi

echo "Creating app bundle at: $APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$BUILD_OUTPUT_PATH" "$APP_DIR/Contents/MacOS/$APP_EXECUTABLE_NAME"
chmod +x "$APP_DIR/Contents/MacOS/$APP_EXECUTABLE_NAME"

write_atomic "$APP_DIR/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDisplayName</key>
  <string>${APP_NAME}</string>
  <key>CFBundleExecutable</key>
  <string>${APP_EXECUTABLE_NAME}</string>
  <key>CFBundleIdentifier</key>
  <string>${APP_BUNDLE_ID}</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${APP_NAME}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>0.4.0.rc.1</string>
  <key>CFBundleVersion</key>
  <string>6</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>NSMicrophoneUsageDescription</key>
  <string>Echo needs microphone access for hold-to-talk transcription.</string>
  <key>NSServices</key>
  <array>
    <dict>
      <key>NSMenuItem</key>
      <dict>
        <key>default</key>
        <string>Speak with Echo</string>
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

# Sign with a real identity when one is available.
#
# This matters for TCC: an ad-hoc signature has no certificate, so macOS
# identifies the app by the binary's cdhash, which changes on every rebuild and
# orphans the Microphone / Accessibility / PostEvent / Input Monitoring grants.
# Signing with a certificate makes the identity stable, so permissions survive
# rebuilds. Override with ECHO_SIGNING_IDENTITY if needed.
SIGNING_IDENTITY="${ECHO_SIGNING_IDENTITY:-}"
if [ -z "$SIGNING_IDENTITY" ]; then
  SIGNING_IDENTITY="$(security find-identity -v -p codesigning 2>/dev/null \
    | grep -m1 'Apple Development' \
    | sed -E 's/^[^"]*"(.*)"$/\1/' || true)"
fi

if [ -n "$SIGNING_IDENTITY" ]; then
  echo "Signing with identity: $SIGNING_IDENTITY"
  codesign --force --deep --sign "$SIGNING_IDENTITY" --identifier "$APP_BUNDLE_ID" "$APP_DIR"
  echo "TCC permissions will persist across rebuilds."
else
  echo "No code-signing identity found; falling back to ad-hoc signing."
  echo "NOTE: ad-hoc signatures tie TCC permissions to the binary hash, so"
  echo "      Microphone/Accessibility/PostEvent must be re-granted after every"
  echo "      rebuild. See docs/troubleshooting-permissions.md."
  codesign --force --deep --sign - --identifier "$APP_BUNDLE_ID" "$APP_DIR"
fi

if [ -n "${OPENAI_API_KEY:-}" ]; then
  write_atomic "$CONFIG_FILE" 600 <<EOF
{
  "openai_api_key": "${OPENAI_API_KEY}",
  "openai_transcription_model": "${OPENAI_TRANSCRIPTION_MODEL:-gpt-4o-mini-transcribe}",
  "openai_transcription_endpoint": "${OPENAI_TRANSCRIPTION_ENDPOINT:-https://api.openai.com/v1/audio/transcriptions}"
}
EOF
  echo "Wrote config file: $CONFIG_FILE"
else
  echo "OPENAI_API_KEY not set."
  echo "Set API key later in Echo app UI."
fi

if [ "${1:-}" = "--launch-at-login" ]; then
  write_atomic "$LAUNCH_AGENT_PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>
  <string>${APP_BUNDLE_ID}</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/bin/open</string>
    <string>${APP_DIR}</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <false/>
</dict>
</plist>
EOF
  launchctl unload "$LAUNCH_AGENT_PLIST" >/dev/null 2>&1 || true
  launchctl load "$LAUNCH_AGENT_PLIST"
  echo "Launch at login enabled."
fi

echo "Installed app: $APP_DIR"
echo "Launch with Spotlight by searching '${APP_NAME}'."
