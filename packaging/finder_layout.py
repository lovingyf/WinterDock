"""Set Finder's icon positions on the writable volume, then check the read-only copy."""
import struct
import sys
from pathlib import Path

from ds_store import DSStore
from mac_alias import (Alias, Bookmark, Data, URL, kBookmarkPath, kBookmarkVolumePath,
                       kBookmarkVolumeURL, kBookmarkVolumeUUID, kBookmarkVolumeProperties,
                       kCFURLVolumeIsLocal, kCFURLVolumeIsReadOnly, kCFURLVolumeIsEjectable,
                       kCFURLVolumeIsRemovable, kCFURLVolumeIsDiskImage, kCFURLVolumeSupportsPersistentIDs)


root = Path(sys.argv[2]).resolve()
image = root / ".background" / "guide.tiff"
store = root / ".DS_Store"
shortcut = "打开小镇"
positions = {"WinterDock.app": (145, 120), "Applications": (495, 120), shortcut: (495, 249)}
window = {
    "WindowBounds": "{{180, 145}, {640, 508}}",
    "ShowSidebar": False,
    "ShowToolbar": False,
    "ShowTabView": False,
    "ShowPathbar": False,
    "ShowStatusBar": False,
    "ContainerShowSidebar": False,
    "SidebarWidth": 0,
}


def require(ok, message):
    if not ok:
        raise SystemExit(message)


require(image.is_file() and not image.is_symlink(), "缺少安装背景图")
if sys.argv[1] == "write":
    # The alias must refer to the real HFS+ volume, never to the staging directory.
    alias = Alias.for_file(str(image))
    alias.volume.posix_path = b"/Volumes/" + alias.volume.name
    # Modern Finder reads the file bookmark. Keep the build machine's path out.
    bookmark = Bookmark.for_file(str(image))
    volume_path = Path(alias.volume.posix_path.decode())
    properties = bookmark.tocs[0][1]
    properties[kBookmarkVolumePath] = str(volume_path)
    properties[kBookmarkVolumeURL] = URL(volume_path.as_uri() + "/")
    # mac_alias assumes an internal drive. Finder needs the final read-only image type.
    flags = (kCFURLVolumeIsLocal | kCFURLVolumeIsReadOnly | kCFURLVolumeIsEjectable |
             kCFURLVolumeIsRemovable | kCFURLVolumeIsDiskImage | kCFURLVolumeSupportsPersistentIDs)
    mask = properties[kBookmarkVolumeProperties].bytes[8:]
    properties[kBookmarkVolumeProperties] = Data(struct.pack("<Q", flags) + mask)
    with DSStore.open(str(store), "w+") as db:
        db["."]["vSrn"] = ("long", 1)
        db["."]["icvl"] = ("type", b"icnv")
        db["."]["bwsp"] = window
        db["."]["pBBk"] = bookmark
        db["."]["icvp"] = {
            "viewOptionsVersion": 1,
            "backgroundType": 2,
            "backgroundColorRed": 1.0, "backgroundColorGreen": 1.0, "backgroundColorBlue": 1.0,
            "backgroundImageAlias": alias.to_bytes(),
            "gridOffsetX": 0.0, "gridOffsetY": 0.0, "gridSpacing": 100.0,
            "scrollPositionX": 0.0, "scrollPositionY": 0.0,
            "arrangeBy": "none", "showIconPreview": False,
            "showItemInfo": False, "labelOnBottom": True,
            "iconSize": 88.0, "textSize": 13.0,
        }
        for name, location in positions.items():
            db[name]["Iloc"] = location
elif sys.argv[1] == "verify":
    require({f.name for f in root.iterdir() if not f.name.startswith(".")} == set(positions),
            "安装盘只应显示 WinterDock.app、Applications 和打开小镇")
    # The target need not exist on a clean Mac or a CI runner.
    launch = root / shortcut
    require(launch.is_symlink() and launch.readlink() == Path("/Applications/WinterDock.app"),
            "打开小镇必须指向 /Applications/WinterDock.app")
    require(not any(f.suffix.lower() == ".pdf" for f in root.rglob("*")),
            "安装说明只应在访达背景中显示，安装盘中发现了 PDF")
    with DSStore.open(str(store), "r") as db:
        require(db["."]["icvl"] == (b"type", b"icnv"), "访达没有使用图标视图")
        require(db["."]["bwsp"] == window, "访达窗口布局不匹配")
        view = db["."]["icvp"]
        require(view["backgroundType"] == 2 and view["iconSize"] == 88, "图标视图配置不匹配")
        bookmark = db["."]["pBBk"]
        require(bookmark.get(kBookmarkPath) == [".background", "guide.tiff"] and
                bookmark.get(kBookmarkVolumeUUID) == Bookmark.for_file(str(image)).get(kBookmarkVolumeUUID),
                "访达背景书签失效")
        (root.parent / "guide.bookmark").write_bytes(bookmark.to_bytes())
        actual = Alias.from_bytes(view["backgroundImageAlias"])
        expected = Alias.for_file(str(image))
        require(expected.volume.name.decode() == sys.argv[3], "安装盘名称与版本不匹配")
        require(actual.target.posix_path == "/.background/guide.tiff" and
                actual.volume.name == expected.volume.name.decode() and
                actual.target.cnid == expected.target.cnid, "访达背景引用失效")
        for name, location in positions.items():
            require(tuple(db[name]["Iloc"]) == location, f"{name} 图标位置不匹配")
else:
    raise SystemExit("expected write or verify")
