#!/bin/bash
# Builds "Clawd Wallpaper.app" next to this script. With --release, also refreshes the website's downloads.
# Needs only Apple's Command Line Tools.
set -euo pipefail
cd "$(dirname "$0")"
APP="Clawd Wallpaper.app"
mkdir -p "$APP/Contents/MacOS"
# One app for both Apple silicon and Intel.
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
swiftc -O -swift-version 5 Sources/*.swift -target arm64-apple-macosx14.0 -o "$TMP/arm64" &
ARM=$!
swiftc -O -swift-version 5 Sources/*.swift -target x86_64-apple-macosx14.0 -o "$TMP/x86_64"
wait "$ARM"
lipo -create "$TMP/arm64" "$TMP/x86_64" -output "$APP/Contents/MacOS/ClawdWallpaper"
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

if [ "${1:-}" = "--release" ]; then
  OUT="$PWD/../docs/downloads"
  mkdir -p "$OUT"
  "$APP/Contents/MacOS/ClawdWallpaper" --export "../iPhone Wallpaper"
  for f in "../iPhone Wallpaper/"*.mov; do n="$(basename "$f" .mov)"; cp "$f" "../docs/site/iphone-${n#Clawd }.mov"; done
  rm -f "$OUT/Clawd-Wallpaper-Mac.zip" "$OUT/Clawd-Wallpaper-iPhone.zip"
  ditto -c -k --keepParent "$APP" "$OUT/Clawd-Wallpaper-Mac.zip"
  ditto -c -k --keepParent "../iPhone Wallpaper" "$OUT/Clawd-Wallpaper-iPhone.zip"
  echo "Updated $OUT"
fi
