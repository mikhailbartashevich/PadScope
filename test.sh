#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
Tools/compile.sh Sources/{Device,Language,Model,Finish}.swift Tests/Core.swift -o .build/core-tests
.build/core-tests
