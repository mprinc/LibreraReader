#!/bin/bash
# Bump TTS dev build version, build, and install
BUILD_FILE="app/src/main/assets/tts_build.txt"
VER=$(cat "$BUILD_FILE" 2>/dev/null || echo "0")
VER=$((VER + 1))
echo "$VER" > "$BUILD_FILE"
echo "=== TTS dev build: $VER ==="
./gradlew assembleFdroidDebug 2>&1 | tail -3
APK="app/build/outputs/apk/fdroid/debug/Librera Fdroid-9.4.8-arm64.apk"

# Install on first available non-emulator device, fallback to emulator
PHONE=$(adb devices -l 2>/dev/null | grep -v emulator | grep "device " | head -1 | awk '{print $1}')
if [ -n "$PHONE" ]; then
    echo "Installing on phone: $PHONE"
    adb -s "$PHONE" install -r "$APK" 2>&1
else
    echo "No phone found, installing on emulator"
    adb -s emulator-5554 install -r "$APK" 2>&1
fi
echo "=== Deployed TTS dev build: $VER ==="
