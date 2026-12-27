#!/usr/bin/env bash
set -euo pipefail

export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

VERSION="${1:-${RELEASE_TAG:-v0.1.0}}"
BUNDLE_VERSION="${VERSION#v}"
APP_NAME="LMS Studio"
EXECUTABLE_NAME="LMSStudio"
BUNDLE_ID="in.dhruvbhavsar.pocket.lms-studio"

DIST_DIR="$REPO_ROOT/dist"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
DMG_NAME="LMS-Studio-${VERSION}-arm64.dmg"
DMG_PATH="$DIST_DIR/$DMG_NAME"
CHECKSUMS_PATH="$DIST_DIR/SHA256SUMS.txt"
STAGE_DIR="$(mktemp -d "${TMPDIR:-/tmp}/lms-studio-dmg.XXXXXX")"

cleanup() {
  rm -rf "$STAGE_DIR"
}
trap cleanup EXIT

echo "==> Building ${EXECUTABLE_NAME} (release) for ${VERSION}..."
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
BIN_PATH="$BIN_DIR/$EXECUTABLE_NAME"

if [ ! -f "$BIN_PATH" ]; then
  echo "Error: built executable not found at $BIN_PATH" >&2
  exit 1
fi

echo "==> Assembling app bundle: $APP_BUNDLE"
rm -rf "$APP_BUNDLE" "$DMG_PATH" "$CHECKSUMS_PATH"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$EXECUTABLE_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$EXECUTABLE_NAME"

cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>${APP_NAME}</string>
  <key>CFBundleExecutable</key>
  <string>${EXECUTABLE_NAME}</string>
  <key>CFBundleIdentifier</key>
  <string>${BUNDLE_ID}</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>${APP_NAME}</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${BUNDLE_VERSION}</string>
  <key>CFBundleVersion</key>
  <string>${BUNDLE_VERSION}</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.utilities</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
</dict>
</plist>
EOF

echo "==> Ad-hoc signing app bundle..."
codesign --force --deep -s - "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"

echo "==> Packaging DMG: $DMG_PATH"
cp -R "$APP_BUNDLE" "$STAGE_DIR/"
ln -s /Applications "$STAGE_DIR/Applications"

hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$STAGE_DIR" \
  -ov \
  -format UDZO \
  "$DMG_PATH"

echo "==> Writing SHA256SUMS.txt..."
(
  cd "$DIST_DIR"
  shasum -a 256 "$DMG_NAME" > SHA256SUMS.txt
)

echo "==> Done!"
ls -lh "$DMG_PATH" "$CHECKSUMS_PATH"
cat "$CHECKSUMS_PATH"
