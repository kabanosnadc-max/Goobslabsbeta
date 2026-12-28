#!/usr/bin/env bash
# Builds build/GoobTest.apk. Needs: Java 17+, curl, unzip, Android build-tools (zipalign, apksigner) and adb.
set -euo pipefail
cd "$(dirname "$0")"
ROOT=$PWD
VER=4.7.2
LOADER=1.1.65
APKTOOL=3.0.3
CACHE=${CACHE:-$HOME/.cache/goobtest}
mkdir -p "$CACHE" build
get() { [ -f "$CACHE/$2" ] || { curl -fL --retry 3 -o "$CACHE/$2.part" "$1" && mv "$CACHE/$2.part" "$CACHE/$2"; }; }
GH=https://github.com
get $GH/godotengine/godot/releases/download/$VER-stable/Godot_v$VER-stable_linux.x86_64.zip godot-$VER.zip
get $GH/KhronosGroup/OpenXR-SDK-Source/releases/download/release-$LOADER/openxr_loader_for_android-$LOADER.aar loader-$LOADER.aar
get $GH/iBotPeaches/Apktool/releases/download/v$APKTOOL/apktool_$APKTOOL.jar apktool-$APKTOOL.jar
unzip -oq "$CACHE/godot-$VER.zip" -d "$CACHE"
GODOT=$CACHE/Godot_v$VER-stable_linux.x86_64
TPL=$HOME/.local/share/godot/export_templates/$VER.stable
if [ ! -f "$TPL/android_release.apk" ]; then
  get $GH/godotengine/godot/releases/download/$VER-stable/Godot_v$VER-stable_export_templates.tpz templates-$VER.tpz
  mkdir -p "$TPL"
  unzip -oj "$CACHE/templates-$VER.tpz" templates/android_release.apk templates/android_debug.apk templates/version.txt -d "$TPL"
fi

# Android tools: use the SDK's if present (GitHub runners have it), else whatever is on PATH.
SDK=$CACHE/sdk
mkdir -p "$SDK/platform-tools" "$SDK/build-tools/35.0.0"
BT=$(ls -d "${ANDROID_HOME:-/none}"/build-tools/* 2>/dev/null | sort -V | tail -1 || true)
ZIPALIGN=${BT:+$BT/zipalign}; ZIPALIGN=${ZIPALIGN:-$(command -v zipalign)}
APKSIGNER=${BT:+$BT/apksigner}; APKSIGNER=${APKSIGNER:-$(command -v apksigner)}
ADB=${ANDROID_HOME:+$ANDROID_HOME/platform-tools/adb}; [ -x "${ADB:-}" ] || ADB=$(command -v adb)
ln -sf "$ADB" "$SDK/platform-tools/adb"
ln -sf "$APKSIGNER" "$SDK/build-tools/35.0.0/apksigner"
JAVA=${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}
mkdir -p "$HOME/.config/godot"
cat > "$HOME/.config/godot/editor_settings-${VER%.*}.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$SDK"
export/android/java_sdk_path = "$JAVA"
export/android/debug_keystore = "$ROOT/goobtest.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOF

rm -rf build/x build/*.apk
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release Quest build/unsigned.apk
java -jar "$CACHE/apktool-$APKTOOL.jar" d -s -f -o build/x build/unsigned.apk
python3 patch_apk.py build/x "$CACHE/loader-$LOADER.aar"
java -jar "$CACHE/apktool-$APKTOOL.jar" b build/x -o build/patched.apk
"$ZIPALIGN" -f -p 4 build/patched.apk build/aligned.apk
"$APKSIGNER" sign --ks goobtest.keystore --ks-pass pass:android --key-pass pass:android --out build/GoobTest.apk build/aligned.apk
"$APKSIGNER" verify build/GoobTest.apk
rm -rf build/x build/unsigned.apk build/patched.apk build/aligned.apk build/*.idsig
echo "Built build/GoobTest.apk"
