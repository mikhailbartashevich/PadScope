#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=dist/PadScope.app
mkdir -p "$app/Contents/"{MacOS,Resources}
cp Info.plist "$app/Contents/"
Tools/compile.sh Sources/{Artwork,Language,Model,Device}.swift Tools/Icon.swift -o .build/icon
.build/icon .build/PadScope.iconset
if [[ ! -s "$app/Contents/Resources/PadScope.icns" || Tools/Icon.swift -nt "$app/Contents/Resources/PadScope.icns" || Sources/Artwork.swift -nt "$app/Contents/Resources/PadScope.icns" ]]; then
    iconutil -c icns .build/PadScope.iconset -o "$app/Contents/Resources/PadScope.icns"
fi
Tools/compile.sh -O -whole-module-optimization Sources/*.swift -o "$app/Contents/MacOS/PadScope"
codesign --force --sign - --identifier local.padscope.mac "$app"
codesign --verify --strict "$app"
ditto -c -k --norsrc --keepParent "$app" dist/PadScope-macOS.zip
