#!/bin/bash
# Makes Scene.cs from the Android app's Scene.java, so that both draw the very same thing. Run it after changing Scene.java.
set -euo pipefail
cd "$(dirname "$0")"
{
  echo "// Made by port.sh from ClawdAndroid/src/clawd/wallpaper/Scene.java. Change that file, not this one."
  sed -E -e 's/^package .*/namespace Clawd {/' -e 's/public final class/public sealed class/' -e 's/static final/static readonly/' -e 's/^( *)(public )?final /\1\2readonly /' \
    -e 's/boolean/bool/g' -e 's/String/string/g' -e 's/\.length\(\)/.Length/g' -e 's/\.length/.Length/g' -e 's/\.charAt\(([a-z])\)/[\1]/g' \
    ../ClawdAndroid/src/clawd/wallpaper/Scene.java
  echo "}"
} > Scene.cs
