#!/bin/bash
# Builds "Clawd Wallpaper.app" next to this script. Needs only Apple's Command Line Tools.
set -euo pipefail
cd "$(dirname "$0")"
APP="Clawd Wallpaper.app"
mkdir -p "$APP/Contents/MacOS"
swiftc -O -swift-version 5 Sources/*.swift -target "$(uname -m)-apple-macosx14.0" -o "$APP/Contents/MacOS/ClawdWallpaper"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.clawd.wallpaper</string>
<key>CFBundleName</key><string>Clawd Wallpaper</string>
<key>CFBundleExecutable</key><string>ClawdWallpaper</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
<key>NSPhotoLibraryAddUsageDescription</key><string>Saves the moving iPhone wallpaper to your photo library.</string>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "Built $PWD/$APP"
