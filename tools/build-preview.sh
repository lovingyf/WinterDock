#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

case "${1:-}" in
    demo) preview_sources=(tools/previews/{GamePilot,Render}.swift) ;;
    habitat-preview) preview_sources=(tools/previews/HabitatPreview.swift) ;;
    journal-preview) preview_sources=(tools/previews/JournalPreview.swift) ;;
    *) echo "用法：bash tools/build-preview.sh {demo|habitat-preview|journal-preview}" >&2; exit 2 ;;
esac

source tools/swift-sources.sh
mkdir -p build/modulecache
swiftc -O -module-cache-path build/modulecache "${shared_sources[@]}" "${preview_sources[@]}" -o "build/$1"
