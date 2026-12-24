#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build/modulecache
source tools/swift-sources.sh
swiftc -module-cache-path build/modulecache "${shared_sources[@]}" \
    Sources/App/ChristmasCountdown.swift Sources/App/ReleaseUpdates.swift tools/previews/GamePilot.swift Tests/*.swift -o build/checks
if [[ "${1:-}" == "--town-only" ]]; then build/checks --town-only
elif [[ "${1:-}" == "--opening-only" ]]; then build/checks --opening-only
elif [[ "${1:-}" == "--panel-only" ]]; then build/checks "$@"
elif [[ "${1:-}" == "--countdown-only" ]]; then build/checks --countdown-only
elif [[ "${1:-}" == "--idle-range-only" ]]; then build/checks --idle-range-only
elif [[ "${1:-}" == "--deer-only" ]]; then build/checks --deer-only
elif [[ "${1:-}" == "--turn-only" ]]; then build/checks --turn-only
elif [[ "${1:-}" == "--scene-ui-only" ]]; then build/checks --scene-ui-only
elif [[ "${1:-}" == "--living-only" ]]; then build/checks --living-only
else build/checks; fi
if [[ "${1:-}" == "--app" ]]; then
    bash build.sh
    python3 Tests/NativeCheck.py
fi
