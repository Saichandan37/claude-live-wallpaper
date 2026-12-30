#!/bin/bash
# Builds Clawd-Wallpaper-Android.apk with the Android SDK's own tools, no Gradle. Needs ANDROID_HOME and a JDK (17 or later).
# Signs with KEYSTORE (password in KEYSTORE_PASS), or with a throwaway key if there is none:
# Android only updates an app over one with the same key, so without it a new version needs the old one uninstalled.
set -euo pipefail
cd "$(dirname "$0")"
TOOLS="$(ls -d "$ANDROID_HOME"/build-tools/* | grep -v -- '-rc' | sort -V | tail -1)"
JAR="$(ls -d "$ANDROID_HOME"/platforms/android-[0-9]* | grep -E 'android-[0-9]+$' | sort -V | tail -1)/android.jar"
OUT="${1:-Clawd-Wallpaper-Android.apk}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
"$TOOLS/aapt2" compile --dir res -o "$TMP/res.zip"
"$TOOLS/aapt2" link -I "$JAR" --manifest AndroidManifest.xml --java "$TMP/gen" -o "$TMP/app.apk" "$TMP/res.zip"
javac -source 11 -target 11 -nowarn -classpath "$JAR" -d "$TMP/classes" $(find src "$TMP/gen" -name '*.java')
"$TOOLS/d8" --release --min-api 26 --lib "$JAR" --output "$TMP" $(find "$TMP/classes" -name '*.class')
(cd "$TMP" && zip -q app.apk classes.dex)
"$TOOLS/zipalign" -f 4 "$TMP/app.apk" "$TMP/aligned.apk"
if [ -z "${KEYSTORE:-}" ]; then
  KEYSTORE="$TMP/key.jks"; export KEYSTORE_PASS="$(openssl rand -hex 16)"
  keytool -genkeypair -keystore "$KEYSTORE" -storepass:env KEYSTORE_PASS -keypass:env KEYSTORE_PASS -alias clawd -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Clawd Wallpaper" 2>/dev/null
fi
"$TOOLS/apksigner" sign --ks "$KEYSTORE" --ks-pass env:KEYSTORE_PASS --out "$OUT" "$TMP/aligned.apk"
rm -f "$OUT.idsig"
"$TOOLS/apksigner" verify "$OUT"
echo "Built $OUT"
