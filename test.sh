#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
Tools/compile.sh Sources/{Device,Language,Model,History,WriteRequest,ButtonTest,Telemetry,Finish}.swift Tests/{Core,DiagnosticTests}.swift -o .build/core-tests
.build/core-tests
