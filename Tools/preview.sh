#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
cp Resources/DualSense.png .build/
Tools/compile.sh Sources/{Artwork,ControllerArt,Finish,Language,Model,ButtonTest,Telemetry,Device,Store,MainView,Panels,ButtonsView,InfoView}.swift Tests/Preview.swift -o .build/preview
