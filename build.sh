#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

export JAVA_HOME="/usr/lib/jvm/java-17-openjdk-amd64"
export ANDROID_HOME="/home/zaaammm/Android/sdk"
export PATH="$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$HOME/.local/bin:$PATH"

GODOT="${GODOT_BIN:-$HOME/.local/bin/godot}"
APK="build/odm-gear-vr.apk"
WIN="build/odm-gear-vr.exe"
LIN="build/odm-gear-vr.x86_64"

mkdir -p build

build_android() {
  "$GODOT" --headless --path . --export-debug "Android" "$APK"
  echo "Built: $APK"
}

build_windows() {
  "$GODOT" --headless --path . --export-release "Windows Desktop" "$WIN"
  echo "Built: $WIN"
}

build_linux() {
  "$GODOT" --headless --path . --export-release "Linux" "$LIN"
  echo "Built: $LIN"
}

case "${1:-}" in
  "")
    build_android
    ;;
  --install)
    build_android
    adb install -r "$APK"
    adb logcat -c
    echo "Installed. Launch 'ODM Gear VR' from PICO 4 Library > Unknown Sources."
    echo "Watch logs with: adb logcat -s godot"
    ;;
  --windows)
    build_windows
    ;;
  --linux)
    build_linux
    ;;
  --desktop)
    build_windows
    build_linux
    ;;
  --all)
    build_android
    build_windows
    build_linux
    ;;
  *)
    echo "Usage: $0 [--install|--windows|--linux|--desktop|--all]" >&2
    exit 1
    ;;
esac
