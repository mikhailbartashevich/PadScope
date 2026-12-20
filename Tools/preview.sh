#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
Tools/compile.sh Sources/{Artwork,Language,Model,Device,Store,MainView,Panels}.swift Tests/Preview.swift -o .build/preview
