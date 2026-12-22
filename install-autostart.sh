#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_APP="${PROJECT_DIR}/build/MacPulse.app"
TARGET_APP="/Applications/MacPulse.app"
LABEL="com.bitcorp.MacPulse"
LAUNCH_AGENTS_DIR="${HOME}/Library/LaunchAgents"
PLIST_PATH="${LAUNCH_AGENTS_DIR}/${LABEL}.plist"
EXEC_PATH="${TARGET_APP}/Contents/MacOS/MacPulse"
USER_UID="$(id -u)"

if [ ! -d "${SOURCE_APP}" ]; then
  echo "Error: ${SOURCE_APP} not found. Run build.sh first." >&2
  exit 1
fi

echo "Stopping any running ${LABEL} instance..."
launchctl bootout "gui/${USER_UID}/${LABEL}" 2>/dev/null || true
pkill -x MacPulse 2>/dev/null || true
sleep 1

echo "Installing ${TARGET_APP}..."
rm -rf "${TARGET_APP}"
cp -R "${SOURCE_APP}" "${TARGET_APP}"

mkdir -p "${LAUNCH_AGENTS_DIR}"

cat > "${PLIST_PATH}" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>${LABEL}</string>
    <key>ProgramArguments</key>
    <array>
        <string>${EXEC_PATH}</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <false/>
    <key>LimitLoadToSessionType</key>
    <string>Aqua</string>
    <key>ProcessType</key>
    <string>Interactive</string>
</dict>
</plist>
EOF

plutil -lint "${PLIST_PATH}"

launchctl bootstrap "gui/${USER_UID}" "${PLIST_PATH}"
sleep 1
if ! pgrep -x MacPulse >/dev/null 2>&1; then
  open "${TARGET_APP}"
fi

echo "Autostart enabled via ${PLIST_PATH}"
