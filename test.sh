#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
build="${GLIDEPAD_BUILD:-$PWD/build}"
mkdir -p "$build/modules"
build="$(cd "$build" && pwd -P)"
xcrun swiftc -swift-version 5 -module-cache-path "$build/modules" Sources/{Model,Engine,Templates,Preferences}.swift Tests/main.swift -o "$build/tests"
"$build/tests"
xcrun clang -fobjc-arc -framework Cocoa -framework CoreAudio -framework AudioToolbox Tests/BridgeTests.m -o "$build/bridge-tests"
"$build/bridge-tests"

xcrun clang -fobjc-arc -c Sources/Bridge.m -o "$build/test-bridge.o"
xcrun swiftc -swift-version 5 -whole-module-optimization -module-cache-path "$build/modules" \
    -import-objc-header Sources/Bridge.h Sources/{Model,Engine,Templates,Preferences,Controller,Actions,Map}.swift \
    Tests/ControllerTests.swift "$build/test-bridge.o" -framework Cocoa -framework AudioToolbox -framework CoreAudio \
    -o "$build/controller-tests"
"$build/controller-tests"
