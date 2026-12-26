#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="MacPulse"
APP_BUNDLE="${PROJECT_DIR}/build/${APP_NAME}.app"
MACOS_DIR="${APP_BUNDLE}/Contents/MacOS"
RESOURCES_DIR="${APP_BUNDLE}/Contents/Resources"
ARCH="$(uname -m)"
BRIDGE_OBJ="${PROJECT_DIR}/build/HardwareBridge.o"

echo "Building ${APP_NAME} for ${ARCH}..."
rm -rf "${APP_BUNDLE}" "${BRIDGE_OBJ}"
mkdir -p "${MACOS_DIR}" "${RESOURCES_DIR}"

clang -O2 \
  -arch "${ARCH}" \
  -mmacosx-version-min=14.0 \
  -c "${PROJECT_DIR}/Sources/HardwareBridge.c" \
  -o "${BRIDGE_OBJ}"

swiftc \
  -swift-version 5 \
  -O \
  -target "${ARCH}-apple-macosx14.0" \
  -import-objc-header "${PROJECT_DIR}/Sources/MacPulseBridging.h" \
  -framework SwiftUI \
  -framework AppKit \
  -framework Foundation \
  -framework UserNotifications \
  -framework IOKit \
  -framework CoreWLAN \
  -framework ImageIO \
  -framework CoreAudio \
  -framework CoreMediaIO \
  -framework WidgetKit \
  "${BRIDGE_OBJ}" \
  "${PROJECT_DIR}/Sources/"*.swift \
  -o "${MACOS_DIR}/${APP_NAME}"

rm -f "${BRIDGE_OBJ}"

cp "${PROJECT_DIR}/Resources/Info.plist" "${APP_BUNDLE}/Contents/Info.plist"
if [ -f "${PROJECT_DIR}/Resources/AppIcon.icns" ]; then
  cp "${PROJECT_DIR}/Resources/AppIcon.icns" "${RESOURCES_DIR}/AppIcon.icns"
fi

WIDGET_SRC="${PROJECT_DIR}/WidgetExtension/MacPulseWidgets.swift"
WIDGET_PLIST="${PROJECT_DIR}/Resources/WidgetInfo.plist"
if [ -f "${WIDGET_SRC}" ] && [ -f "${WIDGET_PLIST}" ]; then
  WIDGET_BUNDLE="${APP_BUNDLE}/Contents/PlugIns/MacPulseWidgets.appex"
  mkdir -p "${WIDGET_BUNDLE}/Contents/MacOS"
  cp "${WIDGET_PLIST}" "${WIDGET_BUNDLE}/Contents/Info.plist"
  echo "Building MacPulseWidgets.appex for ${ARCH}..."
  swiftc \
    -swift-version 5 \
    -O \
    -target "${ARCH}-apple-macosx14.0" \
    -application-extension \
    -parse-as-library \
    -framework WidgetKit \
    -framework SwiftUI \
    -framework AppKit \
    "${WIDGET_SRC}" \
    -o "${WIDGET_BUNDLE}/Contents/MacOS/MacPulseWidgets"
  codesign --force --sign - "${WIDGET_BUNDLE}"
fi

codesign --force --deep --sign - "${APP_BUNDLE}"

echo "Build succeeded: ${APP_BUNDLE}"
echo "Jalankan aplikasi dengan: open \"${APP_BUNDLE}\""
