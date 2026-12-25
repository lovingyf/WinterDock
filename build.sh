#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bundle="${1:-build/WinterDock.app}"
variant=RELEASE
case "${2:-}" in
    "") ;;
    --previews) variant=PANEL_PREVIEWS ;;
    --universal) ;;
    *) echo "用法：bash build.sh [应用路径] [--previews | --universal]" >&2; exit 2 ;;
esac
info_plist=Resources/Info.plist
art=Resources/Art
minimum="$(plutil -extract LSMinimumSystemVersion raw "$info_plist")"
mkdir -p "$bundle/Contents/MacOS" "$bundle/Contents/Resources" build/modulecache
cp "$info_plist" "$bundle/Contents/Info.plist"
cp "$art"/{JournalBook,JournalHills,JournalCast,JournalCover,JournalTitle,Encores,Turns,VehicleTurns,DeerNest,SquirrelHome,Daily,Parade,Surprises,Places,Companions,North,Visitors,Cabins,Motion}.png "$bundle/Contents/Resources/"
mkdir -p build/WinterDock.iconset
for points in 16 32 128 256 512; do
    sips -z "$points" "$points" "$art/Icon.png" --out "build/WinterDock.iconset/icon_${points}x${points}.png" >/dev/null
    pixels=$((2*points))
    sips -z "$pixels" "$pixels" "$art/Icon.png" --out "build/WinterDock.iconset/icon_${points}x${points}@2x.png" >/dev/null
done
iconutil -c icns build/WinterDock.iconset -o "$bundle/Contents/Resources/WinterDock.icns"
source tools/swift-sources.sh
compile_winterdock() {
    swiftc -D "$variant" -target "$1-apple-macosx$minimum" -module-name WinterDock \
        -module-cache-path build/modulecache -O "${shared_sources[@]}" Sources/App/*.swift -o "$2"
}
executable="$bundle/Contents/MacOS/WinterDock"
if [[ "${2:-}" == --universal ]]; then
    slices="$(mktemp -d build/slices.XXXXXXXX)"
    trap 'rm -rf "$slices"' EXIT
    for architecture in arm64 x86_64; do
        echo "编译 WinterDock ($architecture)"
        compile_winterdock "$architecture" "$slices/$architecture"
    done
    lipo -create "$slices/arm64" "$slices/x86_64" -output "$executable"
    for architecture in arm64 x86_64; do
        lipo "$executable" -verify_arch "$architecture"
    done
else
    compile_winterdock "$(uname -m)" "$executable"
fi
codesign --force --sign - "$bundle"
codesign --verify --strict --all-architectures "$bundle"
