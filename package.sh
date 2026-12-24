#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

fail() { echo "打包失败：$*" >&2; exit 1; }
usage() {
    echo "用法：bash package.sh [--native-check] [--replace] | --verify"
    echo "构建并校验 outputs/WinterDock-<版本号>.dmg，拖拽箭头和安装步骤直接显示在访达中。"
    echo "--native-check  额外启动测试副本进行原生界面检查，需要已解锁的桌面。"
    echo "--replace       验证成功后替换本地同名 DMG。"
    echo "--verify        仅检查当前版本已有的 DMG。"
}

native=0
replace=0
verify_only=0
for arg in "$@"; do
    case "$arg" in
        --native-check) native=1 ;;
        --replace) replace=1 ;;
        --verify) verify_only=1 ;;
        --help|-h) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done
if (( verify_only && (native || replace) )); then usage >&2; exit 2; fi

[[ "$(uname -s)" == Darwin ]] || fail "请在 macOS 上运行。"
info_plist=Resources/Info.plist
plutil -lint "$info_plist"
version="$(plutil -extract CFBundleShortVersionString raw "$info_plist")"
build="$(plutil -extract CFBundleVersion raw "$info_plist")"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || fail "版本号应为 X.Y.Z。"
[[ "$build" =~ ^[1-9][0-9]*$ ]] || fail "构建号应为正整数。"
output="$PWD/outputs/WinterDock-$version.dmg"
volume_name="WinterDock $version"
if (( verify_only )); then
    [[ -f "$output" ]] || fail "没有找到 ${output}。"
elif [[ -e "$output" || -L "$output" ]]; then
    [[ -f "$output" && ! -L "$output" ]] || fail "输出路径不是普通文件。"
    (( replace )) || fail "同版本 DMG 已存在。可用 --verify 检查，确认替换本地副本时加 --replace。"
fi

mkdir -p build/modulecache outputs
layout_env="build/finder-layout-env"
layout_python="$layout_env/bin/python"
if [[ ! -x "$layout_python" ]]; then
    python3 -m venv "$layout_env" || fail "请安装支持 venv 的 Python 3。"
fi
if ! "$layout_python" -c 'import ds_store, mac_alias' 2>/dev/null ||
   ! cmp -s packaging/finder-requirements.txt "$layout_env/requirements.installed"; then
    echo "准备访达布局依赖（仅安装在 ${layout_env}）"
    "$layout_python" -m pip install --disable-pip-version-check --no-input -r packaging/finder-requirements.txt
    cp packaging/finder-requirements.txt "$layout_env/requirements.installed"
fi

scratch="$(mktemp -d "$PWD/build/package.XXXXXXXX")"
mount="$scratch/volume"
mounted=0
cleanup() {
    if (( mounted )) && ! hdiutil detach -quiet "$mount"; then
        echo "无法卸载 ${mount}，暂时保留 ${scratch}。" >&2
        return
    fi
    rm -rf "$scratch"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

verify_dmg() {
    echo "校验 DMG 并只读挂载"
    hdiutil verify -quiet "$1"
    mkdir -p "$mount"
    hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$mount" "$1"
    mounted=1
    local app="$mount/WinterDock.app"
    local exe="$app/Contents/MacOS/WinterDock"
    [[ -x "$exe" && ! -L "$app" ]] || fail "缺少 WinterDock.app 或可执行文件。"
    [[ -L "$mount/Applications" && "$(readlink "$mount/Applications")" == /Applications ]] || fail "应用程序链接错误。"
    cmp "$app/Contents/Info.plist" "$info_plist"
    codesign --verify --strict --all-architectures "$app"
    for arch in arm64 x86_64; do
        lipo "$exe" -verify_arch "$arch" || fail "缺少 $arch 架构。"
    done
    "$layout_python" packaging/finder_layout.py verify "$mount" "$volume_name"
    swift -module-cache-path build/modulecache packaging/FinderGuide.swift "$scratch" --verify
    hdiutil detach -quiet "$mount"
    mounted=0
    echo "已核验 $version ($build) 的双架构应用、签名完整性、访达布局、应用程序链接和启动快捷方式。"
}

create_dmg() {
    local edit="$scratch/layout.dmg"
    mkdir -p "$payload/.background" "$mount"
    swift -module-cache-path build/modulecache packaging/FinderGuide.swift "$scratch"
    tiffutil -cathidpicheck "$scratch/guide-1x.tiff" "$scratch/guide-2x.tiff" \
        -out "$payload/.background/guide.tiff"
    hdiutil create -quiet -fs HFS+ -format UDRW -volname "$volume_name" \
        -srcfolder "$payload" "$edit"
    hdiutil attach -quiet -readwrite -nobrowse -noautoopen -mountpoint "$mount" "$edit"
    mounted=1
    "$layout_python" packaging/finder_layout.py write "$mount"
    hdiutil detach -quiet "$mount"
    mounted=0
    hdiutil convert -quiet "$edit" -format UDZO -o "$image"
}

if (( verify_only )); then
    verify_dmg "$output"
else
    echo "开始打包 WinterDock $version ($build)"
    bash test.sh
    payload="$scratch/payload"
    mkdir "$payload"
    bash build.sh "$payload/WinterDock.app" --universal
    if (( native )); then python3 Tests/NativeCheck.py "$payload/WinterDock.app"; fi
    ln -s /Applications "$payload/Applications"
    ln -s /Applications/WinterDock.app "$payload/打开小镇"
    image="$scratch/WinterDock.dmg"
    create_dmg
    verify_dmg "$image"
    if (( replace )); then
        mv -f "$image" "$output"
    else
        mv -n "$image" "$output"
        [[ ! -e "$image" ]] || fail "目标文件已存在，未覆盖。"
    fi
fi
echo "SHA-256"
shasum -a 256 "$output"
