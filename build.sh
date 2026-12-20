#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build/ModuleCache
swiftc -target arm64-apple-macosx15.0 -swift-version 5 -O -whole-module-optimization \
    -module-cache-path .build/ModuleCache Sources/Harmonium/*.swift -o .build/Harmonium
bundle=Harmonium.app/Contents
mkdir -p "$bundle"/{MacOS,Resources}
install -m 755 .build/Harmonium "$bundle/MacOS/Harmonium"
cp Resources/Info.plist "$bundle/"
cp Resources/Harmonium.icns "$bundle/Resources/"
plutil -lint "$bundle/Info.plist"
codesign --force --sign - --timestamp=none Harmonium.app
codesign --verify --strict --verbose=2 Harmonium.app
echo "Built $PWD/Harmonium.app"
