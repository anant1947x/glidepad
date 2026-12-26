#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
build="${GLIDEPAD_BUILD:-$PWD/build}"
mkdir -p "$build/modules"
swiftc -swift-version 5 -module-cache-path "$build/modules" Sources/{Model,Engine,Templates,Preferences}.swift Tests/main.swift -o "$build/tests"
"$build/tests"
clang -fobjc-arc -framework Cocoa -framework CoreAudio -framework AudioToolbox Tests/BridgeTests.m -o "$build/bridge-tests"
"$build/bridge-tests"
