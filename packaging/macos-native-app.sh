#!/usr/bin/env bash
# Build the native Swift menu bar app (Snaptext.app) without requiring Xcode.
#
#   bash packaging/macos-native-app.sh
#
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP="${ROOT_DIR}/Snaptext.app"
VERSION="${SNAPTEXT_VERSION:-0.3.0}"

cd "${ROOT_DIR}/macos"
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
EXECUTABLE="${BIN_DIR}/SnaptextApp"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$EXECUTABLE" "$APP/Contents/MacOS/Snaptext"
chmod +x "$APP/Contents/MacOS/Snaptext"
if [ -f "${ROOT_DIR}/macos/Resources/AppIcon.icns" ]; then
  cp "${ROOT_DIR}/macos/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
fi

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleExecutable</key> <string>Snaptext</string>
  <key>CFBundleIconFile</key> <string>AppIcon</string>
  <key>CFBundleIdentifier</key> <string>io.github.dparksports.snaptext.macos</string>
  <key>CFBundleName</key> <string>Snaptext</string>
  <key>CFBundleDisplayName</key> <string>Snaptext</string>
  <key>CFBundlePackageType</key> <string>APPL</string>
  <key>CFBundleShortVersionString</key> <string>${VERSION}</string>
  <key>CFBundleVersion</key> <string>1</string>
  <key>LSMinimumSystemVersion</key> <string>13.0</string>
  <key>LSUIElement</key> <true/>
  <key>NSScreenCaptureUsageDescription</key>
  <string>Snaptext needs Screen Recording access to capture text from any region on your screen.</string>
  <key>NSMicrophoneUsageDescription</key>
  <string>Snaptext needs Microphone access for local speech-to-text transcription.</string>
  <key>NSSpeechRecognitionUsageDescription</key>
  <string>Snaptext uses on-device Speech Recognition to transcribe your voice to the clipboard.</string>
</dict>
</plist>
EOF

# Ad-hoc sign so macOS grants consistent local permissions across launches.
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true

echo "Built native app: $APP (v${VERSION})"
