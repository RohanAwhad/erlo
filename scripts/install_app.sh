#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="SuperWhisper"
APP_DIR="$HOME/Applications/${APP_NAME}.app"
APP_EXECUTABLE_NAME="${APP_NAME}"
APP_BUNDLE_ID="com.superwhisper.app"
CONFIG_DIR="$HOME/Library/Application Support/SuperWhisper"
CONFIG_FILE="$CONFIG_DIR/config.json"
LAUNCH_AGENT_DIR="$HOME/Library/LaunchAgents"
LAUNCH_AGENT_PLIST="$LAUNCH_AGENT_DIR/${APP_BUNDLE_ID}.plist"

if ! command -v swift >/dev/null 2>&1; then
  echo "swift not found in PATH"
  exit 1
fi

echo "Building release binary..."
swift build -c release --package-path "$ROOT_DIR"

BUILD_OUTPUT_PATH="$ROOT_DIR/.build/release/superwhisper"
if [ ! -f "$BUILD_OUTPUT_PATH" ]; then
  echo "Expected build output not found: $BUILD_OUTPUT_PATH"
  exit 1
fi

echo "Creating app bundle at: $APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$BUILD_OUTPUT_PATH" "$APP_DIR/Contents/MacOS/$APP_EXECUTABLE_NAME"
chmod +x "$APP_DIR/Contents/MacOS/$APP_EXECUTABLE_NAME"

cat > "$APP_DIR/Contents/Info.plist" <<EOF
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
  <string>0.1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSMicrophoneUsageDescription</key>
  <string>SuperWhisper needs microphone access for hold-to-talk transcription.</string>
</dict>
</plist>
EOF

if [ -n "${OPENAI_API_KEY:-}" ]; then
  mkdir -p "$CONFIG_DIR"
  cat > "$CONFIG_FILE" <<EOF
{
  "openai_api_key": "${OPENAI_API_KEY}",
  "openai_transcription_model": "${OPENAI_TRANSCRIPTION_MODEL:-gpt-4o-mini-transcribe}",
  "openai_transcription_endpoint": "${OPENAI_TRANSCRIPTION_ENDPOINT:-https://api.openai.com/v1/audio/transcriptions}"
}
EOF
  echo "Wrote config file: $CONFIG_FILE"
else
  echo "OPENAI_API_KEY not set."
  echo "Create config file at: $CONFIG_FILE"
fi

if [ "${1:-}" = "--launch-at-login" ]; then
  mkdir -p "$LAUNCH_AGENT_DIR"
  cat > "$LAUNCH_AGENT_PLIST" <<EOF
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
