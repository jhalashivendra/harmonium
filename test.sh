#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build/ModuleCache
flags=(-swift-version 5 -target arm64-apple-macosx15.0 -module-cache-path .build/ModuleCache)
swiftc "${flags[@]}" Sources/Harmonium/Instrument.swift Tests/InstrumentChecks.swift -o .build/instrument-checks
.build/instrument-checks
swiftc "${flags[@]}" -O Sources/Harmonium/ReedEngine.swift Tests/Audio/AudioChecks.swift -o .build/audio-checks
.build/audio-checks
if [[ ${1:-} == --window ]]; then
    swiftc "${flags[@]}" -D CHECK_UI Sources/Harmonium/*.swift Tests/WindowChecks.swift -o .build/window-checks
    .build/window-checks
fi
