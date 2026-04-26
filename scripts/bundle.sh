#!/usr/bin/env bash
# Build a release Wacrawl.app bundle from the SwiftPM artifact.
# Usage: ./scripts/bundle.sh [output-dir]
set -euo pipefail

cd "$(dirname "$0")/.."
OUT="${1:-build}"
APP="$OUT/Wacrawl.app"

echo "==> swift build -c release"
swift build -c release

BIN="$(swift build -c release --show-bin-path)/Wacrawl"
[ -f "$BIN" ] || { echo "binary not found at $BIN" >&2; exit 1; }

echo "==> assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/Wacrawl"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>                   <string>Wacrawl</string>
  <key>CFBundleDisplayName</key>            <string>Wacrawl</string>
  <key>CFBundleIdentifier</key>             <string>com.wacrawl.gui</string>
  <key>CFBundleExecutable</key>             <string>Wacrawl</string>
  <key>CFBundlePackageType</key>            <string>APPL</string>
  <key>CFBundleShortVersionString</key>     <string>0.1.0</string>
  <key>CFBundleVersion</key>                <string>1</string>
  <key>LSMinimumSystemVersion</key>         <string>14.0</string>
  <key>NSHighResolutionCapable</key>        <true/>
  <key>LSApplicationCategoryType</key>      <string>public.app-category.utilities</string>
  <key>NSHumanReadableCopyright</key>       <string>Wacrawl GUI</string>
</dict>
</plist>
PLIST

# Ad-hoc sign so Gatekeeper allows execution after first-launch right-click.
codesign --force --deep --sign - "$APP" >/dev/null 2>&1 || true

echo "==> built: $APP"
