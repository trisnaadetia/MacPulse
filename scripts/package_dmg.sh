#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="${PROJECT_DIR}/build/MacPulse.app"
SKIP_BUILD=0

if [ "${1:-}" = "--skip-build" ]; then
  SKIP_BUILD=1
fi

if [ "${SKIP_BUILD}" -eq 0 ]; then
  bash "${PROJECT_DIR}/build.sh"
fi

if [ ! -d "${APP_BUNDLE}" ]; then
  echo "App bundle not found: ${APP_BUNDLE}" >&2
  exit 1
fi

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${PROJECT_DIR}/Resources/Info.plist")"
OUT_DMG="${PROJECT_DIR}/build/MacPulse-v${VERSION}.dmg"
OUT_SHA="${OUT_DMG}.sha256"
STAGE_DIR="$(mktemp -d "/tmp/macpulse-dmg-XXXXXX")"

cleanup() {
  rm -rf "${STAGE_DIR}"
}
trap cleanup EXIT

cp -R "${APP_BUNDLE}" "${STAGE_DIR}/MacPulse.app"
ln -s /Applications "${STAGE_DIR}/Applications"

rm -f "${OUT_DMG}" "${OUT_SHA}"
/usr/bin/hdiutil create \
  -volname "MacPulse v${VERSION}" \
  -srcfolder "${STAGE_DIR}" \
  -ov \
  -format UDZO \
  "${OUT_DMG}"

shasum -a 256 "${OUT_DMG}" > "${OUT_SHA}"

echo "DMG created: ${OUT_DMG}"
echo "Checksum: ${OUT_SHA}"
cat "${OUT_SHA}"
