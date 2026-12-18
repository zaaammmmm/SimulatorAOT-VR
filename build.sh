#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

export JAVA_HOME="/usr/lib/jvm/java-17-openjdk-amd64"
export ANDROID_HOME="/home/zaaammm/Android/sdk"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$HOME/.local/bin:$PATH"

GODOT="${GODOT_BIN:-$HOME/.local/bin/godot}"
APK="build/odm-gear-vr.apk"

mkdir -p build
"$GODOT" --headless --path . --export-debug "Android" "$APK"
echo "Built: $APK"

if [[ "${1:-}" == "--install" ]]; then
  adb install -r "$APK"
  adb logcat -c
  echo "Installed. Launch 'ODM Gear VR' from PICO 4 Library > Unknown Sources."
  echo "Watch logs with: adb logcat -s godot"
fi
