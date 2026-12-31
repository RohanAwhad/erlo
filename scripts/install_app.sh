#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Erlo"
APP_EXECUTABLE_NAME="${APP_NAME}"
APP_DIR="$HOME/Applications/${APP_NAME}.app"
CONFIG_DIR="$HOME/Library/Application Support/Erlo"
CONFIG_FILE="$CONFIG_DIR/config.json"
LAUNCH_AGENT_DIR="$HOME/Library/LaunchAgents"
BACKUP_DIR="$HOME/Library/Application Support/Erlo/Legacy"

# legacy-identifiers:start
# Echo-era compatibility identities and paths. These are retained only so an upgrade
# can verify, back up and retarget the previous installation; they are not current naming.
APP_BUNDLE_ID="com.echo.app"
LEGACY_APP_NAME="Echo"
LEGACY_APP_DIR="$HOME/Applications/Echo.app"
LEGACY_CONFIG_FILE="$HOME/Library/Application Support/Echo/config.json"
LEGACY_AGENT_LABEL="com.echo.app"
# legacy-identifiers:end

LAUNCH_AGENT_PLIST="$LAUNCH_AGENT_DIR/${APP_BUNDLE_ID}.plist"

REQUEST_LAUNCH_AT_LOGIN=false
if [ "${1:-}" = "--launch-at-login" ]; then
  REQUEST_LAUNCH_AT_LOGIN=true
fi

# Write stdin to a target path atomically (mktemp in the same directory + rename)
# so a running Erlo never observes a half-written config or launch agent. Mode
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

plist_value() {
  /usr/bin/plutil -extract "$2" raw -o - "$1" 2>/dev/null
}

# A verified app has the retained bundle id, the expected executable name and a
# present executable. Foreign bundles are never moved or rewritten.
verify_app() {
  local app="$1"
  local expected="$2"
  local info identifier executable
  [ -d "$app" ] || return 1
  info="$app/Contents/Info.plist"
  [ -f "$info" ] || return 1
  identifier="$(plist_value "$info" CFBundleIdentifier)" || return 1
  [ "$identifier" = "$APP_BUNDLE_ID" ] || return 1
  executable="$(plist_value "$info" CFBundleExecutable)" || return 1
  [ "$executable" = "$expected" ] || return 1
  [ -x "$app/Contents/MacOS/$expected" ] || return 1
  return 0
}

# Strict shape check matching the app's LegacyLoginItem parser: fixed label and
# open-proxy arguments, RunAtLoad true, KeepAlive false, optional Boolean Disabled,
# no other top-level keys, and a target app that verifies.
verify_agent_plist() {
  local plist="$1"
  local expected="$2"
  local keys key label run_at_load keep_alive open_program target disabled
  [ -f "$plist" ] && [ ! -L "$plist" ] || return 1
  /usr/bin/plutil -lint "$plist" >/dev/null 2>&1 || return 1
  keys="$(/usr/bin/plutil -p "$plist" 2>/dev/null | sed -n 's/^  "\([^"]*\)" =>.*/\1/p')" || return 1
  [ -n "$keys" ] || return 1
  while IFS= read -r key; do
    case "$key" in
      Label|ProgramArguments|RunAtLoad|KeepAlive|Disabled) ;;
      *) return 1 ;;
    esac
  done <<< "$keys"
  label="$(plist_value "$plist" Label)" || return 1
  [ "$label" = "$LEGACY_AGENT_LABEL" ] || return 1
  run_at_load="$(plist_value "$plist" RunAtLoad)" || return 1
  [ "$run_at_load" = "true" ] || return 1
  keep_alive="$(plist_value "$plist" KeepAlive)" || return 1
  [ "$keep_alive" = "false" ] || return 1
  open_program="$(plist_value "$plist" ProgramArguments.0)" || return 1
  [ "$open_program" = "/usr/bin/open" ] || return 1
  target="$(plist_value "$plist" ProgramArguments.1)" || return 1
  if /usr/bin/plutil -extract ProgramArguments.2 raw -o - "$plist" >/dev/null 2>&1; then
    return 1
  fi
  case "$target" in
    /*) ;;
    *) return 1 ;;
  esac
  verify_app "$target" "$expected" || return 1
  if printf '%s\n' "$keys" | grep -qx 'Disabled'; then
    disabled="$(plist_value "$plist" Disabled)" || return 1
    case "$disabled" in
      true|false) ;;
      *) return 1 ;;
    esac
  fi
  return 0
}

# Returns 0 when the agent is disabled, either in its plist or through a durable
# launchctl disabled-services override. Returns 1 when enabled, 2 on an unreadable
# disabled-services query.
agent_is_disabled() {
  local plist="$1"
  local disabled="false"
  local override=""
  local disabled_output=""
  if /usr/bin/plutil -extract Disabled raw -o - "$plist" >/dev/null 2>&1; then
    disabled="$(plist_value "$plist" Disabled)" || return 2
  fi
  # Capture launchctl's own exit status before parsing; an unreadable query is
  # an honest failure, never an implicit "enabled" that later flips the state.
  if ! disabled_output="$(launchctl print-disabled "gui/$(id -u)" 2>/dev/null)"; then
    return 2
  fi
  if ! override="$(printf '%s\n' "$disabled_output" \
    | awk -v label="\"$LEGACY_AGENT_LABEL\"" '$1 == label && $2 == "=>" { print $3 }')"; then
    return 2
  fi
  if [ "$override" = "true" ]; then
    disabled="true"
  fi
  [ "$disabled" = "true" ]
}

write_launch_agent() {
  local target="$1"
  local disabled="${2:-false}"
  local disabled_entry=""
  if [ "$disabled" = "true" ]; then
    disabled_entry=$'  <key>Disabled</key>\n  <true/>'
  fi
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
    <string>${target}</string>
  </array>
  <key>RunAtLoad</key>
  <true/>
  <key>KeepAlive</key>
  <false/>
${disabled_entry}
</dict>
</plist>
EOF
}

if ! command -v swift >/dev/null 2>&1; then
  echo "swift not found in PATH"
  exit 1
fi

echo "Building release binary..."
swift build -c release --package-path "$ROOT_DIR"

BUILD_OUTPUT_PATH="$ROOT_DIR/.build/release/Erlo"
if [ ! -f "$BUILD_OUTPUT_PATH" ]; then
  echo "Expected build output not found: $BUILD_OUTPUT_PATH"
  exit 1
fi

STAMP="$(date +%Y%m%d-%H%M%S)-$$-${RANDOM:-0}"

# Step 1: before moving the old app or writing any agent, capture a verified
# previous-name login agent: unload the old job and byte-copy its original plist
# into the Erlo Legacy backup directory. The backup is never deleted.
LEGACY_AGENT_FOUND=false
LEGACY_AGENT_ENABLED=false
LEGACY_AGENT_BACKUP=""
if [ -f "$LAUNCH_AGENT_PLIST" ] && verify_agent_plist "$LAUNCH_AGENT_PLIST" "$LEGACY_APP_NAME"; then
  LEGACY_AGENT_FOUND=true
  agent_disabled_status=0
  agent_is_disabled "$LAUNCH_AGENT_PLIST" || agent_disabled_status=$?
  if [ "$agent_disabled_status" = 0 ]; then
    LEGACY_AGENT_ENABLED=false
  elif [ "$agent_disabled_status" = 1 ]; then
    LEGACY_AGENT_ENABLED=true
  else
    echo "Could not read the previous-name login agent's disabled state; leaving login unchanged."
    exit 1
  fi
  launchctl unload -w "$LAUNCH_AGENT_PLIST" >/dev/null 2>&1 || true
  mkdir -p "$BACKUP_DIR"
  LEGACY_AGENT_BACKUP="$BACKUP_DIR/$(basename "$LAUNCH_AGENT_PLIST").$STAMP"
  suffix=1
  while [ -e "$LEGACY_AGENT_BACKUP" ]; do
    LEGACY_AGENT_BACKUP="$BACKUP_DIR/$(basename "$LAUNCH_AGENT_PLIST").$STAMP-$suffix"
    suffix=$((suffix + 1))
  done
  cp -p "$LAUNCH_AGENT_PLIST" "$LEGACY_AGENT_BACKUP"
  echo "Backed up previous-name login agent to: $LEGACY_AGENT_BACKUP"
fi

# Step 2: move only a verified previous-name app out of the way. Never delete it.
if [ -d "$LEGACY_APP_DIR" ]; then
  if verify_app "$LEGACY_APP_DIR" "$LEGACY_APP_NAME"; then
    LEGACY_APP_BACKUP="$LEGACY_APP_DIR.legacy-$STAMP"
    suffix=1
    while [ -e "$LEGACY_APP_BACKUP" ]; do
      LEGACY_APP_BACKUP="$LEGACY_APP_DIR.legacy-$STAMP-$suffix"
      suffix=$((suffix + 1))
    done
    mv "$LEGACY_APP_DIR" "$LEGACY_APP_BACKUP"
    echo "Moved previous app to: $LEGACY_APP_BACKUP"
  else
    echo "Warning: $LEGACY_APP_DIR is not a verified $LEGACY_APP_NAME bundle; left unchanged."
  fi
fi

# Step 3: install Erlo.app with Erlo Info.plist, Services and executable names.
echo "Creating app bundle at: $APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS"
mkdir -p "$APP_DIR/Contents/Resources"

cp "$BUILD_OUTPUT_PATH" "$APP_DIR/Contents/MacOS/$APP_EXECUTABLE_NAME"
chmod +x "$APP_DIR/Contents/MacOS/$APP_EXECUTABLE_NAME"
cp "$ROOT_DIR/Sources/erlo/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"

write_atomic "$APP_DIR/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDisplayName</key>
  <string>${APP_NAME}</string>
  <key>CFBundleExecutable</key>
  <string>${APP_EXECUTABLE_NAME}</string>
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
  <string>0.8.0</string>
  <key>CFBundleVersion</key>
  <string>11</string>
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

# Sign with a real identity when one is available.
#
# This matters for TCC: an ad-hoc signature has no certificate, so macOS
# identifies the app by the binary's cdhash, which changes on every rebuild and
# orphans the Microphone / Accessibility / PostEvent / Input Monitoring grants.
# Signing with a certificate makes the identity stable, so permissions survive
# rebuilds. The retained bundle id plus this identity carry grants across the rename.
# Override with ERLO_SIGNING_IDENTITY if needed.
SIGNING_IDENTITY="${ERLO_SIGNING_IDENTITY:-}"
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

# Never replace existing settings, in either the Erlo path or the legacy path.
# Legacy config is migrated by the app on first launch.
if [ -n "${OPENAI_API_KEY:-}" ]; then
  if [ -e "$CONFIG_FILE" ] || [ -e "$LEGACY_CONFIG_FILE" ]; then
    echo "Existing settings found; preserving them. Erlo migrates legacy settings on first launch."
  else
    write_atomic "$CONFIG_FILE" 600 <<EOF
{
  "openai_api_key": "${OPENAI_API_KEY}",
  "openai_transcription_model": "${OPENAI_TRANSCRIPTION_MODEL:-gpt-4o-mini-transcribe}",
  "openai_transcription_endpoint": "${OPENAI_TRANSCRIPTION_ENDPOINT:-https://api.openai.com/v1/audio/transcriptions}"
}
EOF
    echo "Wrote config file: $CONFIG_FILE"
  fi
else
  echo "OPENAI_API_KEY not set."
  echo "Set API key later in Erlo app UI."
fi

# Step 4: after installing Erlo.app, write/load the same-path/label agent targeting
# Erlo. A verified previous-name agent is retargeted whether or not the flag was
# passed; an enabled one stays enabled and a disabled one stays disabled.
if [ "$LEGACY_AGENT_FOUND" = true ]; then
  if [ "$LEGACY_AGENT_ENABLED" = true ]; then
    write_launch_agent "$APP_DIR" false
    launchctl load -w "$LAUNCH_AGENT_PLIST"
    echo "Launch at login agent retargeted to Erlo and loaded."
  else
    write_launch_agent "$APP_DIR" true
    echo "Launch at login agent retargeted to Erlo and left disabled."
  fi
elif [ -e "$LAUNCH_AGENT_PLIST" ]; then
  if verify_agent_plist "$LAUNCH_AGENT_PLIST" "$APP_NAME"; then
    if [ "$REQUEST_LAUNCH_AT_LOGIN" = true ]; then
      launchctl unload "$LAUNCH_AGENT_PLIST" >/dev/null 2>&1 || true
      launchctl load -w "$LAUNCH_AGENT_PLIST"
      echo "Launch at login enabled."
    fi
  elif [ "$REQUEST_LAUNCH_AT_LOGIN" = true ]; then
    echo "Conflicting launch agent at $LAUNCH_AGENT_PLIST was not changed; launch at login was not enabled."
  fi
elif [ "$REQUEST_LAUNCH_AT_LOGIN" = true ]; then
  write_launch_agent "$APP_DIR" false
  launchctl load -w "$LAUNCH_AGENT_PLIST"
  echo "Launch at login enabled."
fi

echo "Installed app: $APP_DIR"
echo "Launch with Spotlight by searching '${APP_NAME}'."
