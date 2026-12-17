#!/bin/bash
# Compile l'app dans build/ et lance ses tests.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
swiftc -O -swift-version 5 -parse-as-library -target "$(uname -m)-apple-macos13.0" JaugeConso.swift -o build/JaugeConso
plutil -lint -s Info.plist
build/JaugeConso --selftest
echo "Compilation et tests OK"
