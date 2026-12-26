#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

build="${GLIDEPAD_BUILD:-$PWD/build}"
mkdir -p "$build"
build="$(cd "$build" && pwd -P)"
app="${1:-$build/Glidepad.app}"
mkdir -p "$build/modules" "$build/Glidepad.iconset"
export MACOSX_DEPLOYMENT_TARGET=14.0

# Use a consistent absolute cache path, including when GLIDEPAD_BUILD contains "..".
compiler=(xcrun swiftc -target "$(uname -m)-apple-macosx14.0" -swift-version 5
    -module-cache-path "$build/modules")
xcrun clang -O2 -fobjc-arc -c Sources/Bridge.m -o "$build/Bridge.o"
"${compiler[@]}" -O -whole-module-optimization -import-objc-header Sources/Bridge.h \
    Sources/*.swift "$build/Bridge.o" -framework Cocoa -framework CoreAudio \
    -framework AudioToolbox -o "$build/Glidepad"

icon="${GLIDEPAD_ICON:-}"
if [ -z "$icon" ]; then
    "${compiler[@]}" Icon.swift -o "$build/draw-icon"
    "$build/draw-icon" "$build/Glidepad.iconset"
    icon="$build/Glidepad.icns"
    iconutil -c icns "$build/Glidepad.iconset" -o "$icon"
fi

# Finish compilation before touching the destination app.
plutil -lint Info.plist
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$icon" "$app/Contents/Resources/Glidepad.icns"
cp Info.plist "$app/Contents/"
install -m 755 "$build/Glidepad" "$app/Contents/MacOS/Glidepad"
codesign --force --sign - --identifier local.glidepad.control "$app"
codesign --verify --strict --verbose=2 "$app"
echo "Built $app"
