#!/bin/bash
# Run from the repository root after building the app.
set -euo pipefail
cd "$(dirname "$0")/.."

app="${1:-$PWD/build/Glidepad.app}"
out="${2:-$PWD/build}"
mkdir -p "$out"
out="$(cd "$out" && pwd -P)"
app="$(cd "$app" && pwd -P)"
[[ "$(basename "$app")" == "Glidepad.app" ]]
[[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" == "local.glidepad.control" ]]
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
[[ "$version" =~ ^[0-9]+([.][0-9]+)*$ ]]
arch="$(lipo -archs "$app/Contents/MacOS/Glidepad" | tr ' ' '-')"
name="Glidepad-$version-$arch.dmg"
codesign --verify --strict --deep --verbose=2 "$app"
stage="$(mktemp -d "$out/package.XXXXXXXX")"
mkdir -p "$out/modules"
xcrun swiftc -target "$(uname -m)-apple-macosx14.0" -module-cache-path "$out/modules" \
    Packaging/Backdrop.swift -o "$stage/render"
"$stage/render" "$stage"
python3 -m dmgbuild -s Packaging/settings.py -D "stage=$stage" -D "app=$app" \
    "Glidepad" "$stage/$name"
hdiutil verify "$stage/$name"
mv "$stage/$name" "$out/$name"
(cd "$out" && shasum -a 256 "$name" > "$name.sha256")
echo "Installer: $out/$name"
