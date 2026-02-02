#!/bin/bash
set -e

# Build release
echo "Building release..."
swift build -c release

# Create app bundle structure
APP_NAME="ClusterBar"
APP_BUNDLE="${APP_NAME}.app"
CONTENTS="${APP_BUNDLE}/Contents"
MACOS="${CONTENTS}/MacOS"
RESOURCES="${CONTENTS}/Resources"

echo "Creating app bundle..."
rm -rf "${APP_BUNDLE}"
mkdir -p "${MACOS}"
mkdir -p "${RESOURCES}"

# Copy executable
cp ".build/release/${APP_NAME}" "${MACOS}/${APP_NAME}"

# Copy Info.plist
cp "Sources/ClusterBar/Info.plist" "${CONTENTS}/Info.plist"

# Create a simple icon (using system icon)
# You can replace this with a custom icon later

echo "App bundle created: ${APP_BUNDLE}"
echo ""
echo "To run:"
echo "  open ${APP_BUNDLE}"
echo ""
echo "To install to Applications:"
echo "  cp -r ${APP_BUNDLE} /Applications/"
