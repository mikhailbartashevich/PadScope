#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=dist/PadScope.app
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
mkdir -p .build
cp Resources/{DualSense,SpaceMarine}.png "$app/Contents/Resources/"
CLANG_MODULE_CACHE_PATH="$PWD/.build/modules" swiftc -swift-version 6 -warnings-as-errors -parse-as-library Sources/ControllerIcon.swift Tools/Icon.swift -o .build/icon
.build/icon Resources/SpaceMarine.png .build/PadScope.iconset
icon=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIconFile' "$app/Contents/Info.plist")
iconutil -c icns .build/PadScope.iconset -o "$app/Contents/Resources/$icon"
Tools/compile.sh -O -whole-module-optimization Sources/*.swift -o "$app/Contents/MacOS/PadScope"
codesign --force --sign - --identifier local.padscope.mac "$app"
codesign --verify --strict "$app"
# Rebuilding files inside an existing bundle leaves the outer directory's date unchanged.
# Finder and Spotlight must see a fresh bundle date, including on extraction from the ZIP.
touch "$app"
ditto -c -k --norsrc --keepParent "$app" dist/PadScope-macOS.zip
