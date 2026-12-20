#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=dist/PadScope.app
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
mkdir -p .build
cp Resources/DualSense.png .build/
cp Resources/{DualSense,SpaceMarine}.png "$app/Contents/Resources/"
Tools/compile.sh Sources/{Artwork,ControllerArt,Finish,Language,Model,ButtonTest,Telemetry,Device}.swift Tools/Icon.swift -o .build/icon
.build/icon .build/PadScope.iconset
iconutil -c icns .build/PadScope.iconset -o "$app/Contents/Resources/PadScope.icns"
Tools/compile.sh -O -whole-module-optimization Sources/*.swift -o "$app/Contents/MacOS/PadScope"
codesign --force --sign - --identifier local.padscope.mac "$app"
codesign --verify --strict "$app"
ditto -c -k --norsrc --keepParent "$app" dist/PadScope-macOS.zip
