#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
cp Resources/{DualSense,SpaceMarine}.png .build/
Tools/compile.sh Sources/{Artwork,ControllerArt,ControllerIcon,Finish,Language,Model,History,WriteRequest,ButtonTest,Telemetry,Device,Store,MainView,Panels,ButtonsView,InfoView,WritePanel}.swift Tests/Preview.swift -o .build/preview
