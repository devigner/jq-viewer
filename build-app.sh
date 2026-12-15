#!/bin/bash
# Builds JQ Playground.app in ./build
#
# Optional environment variables:
#   VERSION       version written to Info.plist (default: 1.0)
#   BUILD_NUMBER  build number written to Info.plist (default: 1)
#   ARCHS         space-separated architectures, e.g. "arm64 x86_64" (default: this Mac's)
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="JQ Playground"
EXEC="JQPlayground"
APP="build/$APP_NAME.app"
VERSION="${VERSION:-1.0}"
BUILD_NUMBER="${BUILD_NUMBER:-1}"

BUILD_ARGS=(-c release)
for arch in ${ARCHS:-}; do
  BUILD_ARGS+=(--arch "$arch")
done

# Recent macOS SDKs implement SwiftUI's @State as a macro whose compiler plugin ships only
# with Xcode. Use Xcode when the Command Line Tools are selected; an explicit DEVELOPER_DIR wins.
use_xcode_if_available() {
  [[ -z "${DEVELOPER_DIR:-}" ]] || return 0
  [[ "$(xcode-select -p 2>/dev/null)" == *CommandLineTools* ]] || return 0

  local xcode="/Applications/Xcode.app"
  [[ -d "$xcode" ]] || xcode="$(mdfind "kMDItemCFBundleIdentifier == 'com.apple.dt.Xcode'" | head -n 1)"
  if [[ ! -d "$xcode/Contents/Developer" ]]; then
    echo "Warning: Xcode not found. If the build fails on 'SwiftUIMacros', install Xcode." >&2
    return 0
  fi
  export DEVELOPER_DIR="$xcode/Contents/Developer"
  echo "Using: $xcode"
}
use_xcode_if_available

swift build "${BUILD_ARGS[@]}"
BIN="$(swift build "${BUILD_ARGS[@]}" --show-bin-path)/$EXEC"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$EXEC"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleExecutable</key><string>$EXEC</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIdentifier</key><string>com.solidbriq.jqplayground</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "Built: $APP"
echo "Run:   open \"$APP\"   (or drag it into /Applications)"
