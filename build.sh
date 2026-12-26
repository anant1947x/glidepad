#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
build="${GLIDEPAD_BUILD:-$PWD/build}"
app="${1:-$build/Glidepad.app}"
mkdir -p "$build/modules" "$build/Glidepad.iconset" "$app/Contents/MacOS" "$app/Contents/Resources"
export MACOSX_DEPLOYMENT_TARGET=14.0
clang -O2 -fobjc-arc -c Sources/Bridge.m -o "$build/Bridge.o"
if [ -n "${GLIDEPAD_ICON:-}" ]; then
cp "$GLIDEPAD_ICON" "$app/Contents/Resources/Glidepad.icns"
else
swiftc -target "$(uname -m)-apple-macosx14.0" -swift-version 5 -module-cache-path "$build/modules" Icon.swift -o "$build/draw-icon"
"$build/draw-icon" "$build/Glidepad.iconset"
iconutil -c icns "$build/Glidepad.iconset" -o "$app/Contents/Resources/Glidepad.icns"
fi
cp Info.plist "$app/Contents/"
swiftc -target "$(uname -m)-apple-macosx14.0" -swift-version 5 -O -whole-module-optimization -module-cache-path "$build/modules" -import-objc-header Sources/Bridge.h Sources/*.swift "$build/Bridge.o" -framework Cocoa -framework CoreAudio -framework AudioToolbox -o "$build/Glidepad"
cp "$build/Glidepad" "$app/Contents/MacOS/Glidepad"
codesign --force --sign - --identifier local.glidepad.control "$app"
codesign --verify --strict --verbose=2 "$app"
echo "Built $app"
