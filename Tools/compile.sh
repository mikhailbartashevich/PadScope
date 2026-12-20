#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
export MACOSX_DEPLOYMENT_TARGET=26.0
export CLANG_MODULE_CACHE_PATH="$PWD/.build/modules"
clang -Wall -Werror -O2 -c Sources/HID.c -o .build/HID.o
swiftc -swift-version 6 -warnings-as-errors -parse-as-library -import-objc-header Sources/HID.h -framework IOKit -framework CoreFoundation .build/HID.o "$@"
