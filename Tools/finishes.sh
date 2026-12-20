#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
cp Resources/{DualSense,SpaceMarine}.png .build/
Tools/compile.sh -O Sources/{Artwork,ControllerArt,ControllerIcon,Finish,Language,Model,ButtonTest,Telemetry,Device}.swift Tests/Finishes.swift -o .build/finish-preview
.build/finish-preview
