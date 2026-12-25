# 开发与发布

以下命令在仓库根目录运行。[返回首页](../README.md)

## 目录与预览

| 目录 | 用途 |
| --- | --- |
| [Sources/App](../Sources/App) · [Scene](../Sources/Scene) | 窗口、设置面板、场景绘制和 Dock 跟随 |
| [Sources/Habitats](../Sources/Habitats) · [Town](../Sources/Town) | 伙伴动作、互动故事和图鉴 |
| [Sources/Shows](../Sources/Shows) · [Games](../Sources/Games) | 开场、彩蛋和小游戏 |
| [Tests](../Tests) · [tools](../tools) | 回归测试、原生自检和离屏预览 |
| [Resources](../Resources) · [packaging](../packaging) | 美术、版本配置和安装盘布局 |
| [outputs](../outputs) | 可提交的演示和仅留在本地的 DMG |
| `build/` · `work/` | 本地构建、缓存、调试帧与验收记录 |

导出日常场景预览图，或使用 FFmpeg 将开场动画保存为视频。

```bash
bash tools/build-preview.sh habitat-preview
build/habitat-preview --narrow --size=80 build/Habitats-Narrow.png

bash tools/build-preview.sh demo
build/demo --opening | ffmpeg -f rawvideo -pixel_format bgra -video_size 1942x810 \
  -framerate 30 -i pipe:0 -c:v libx264 -crf 16 -pix_fmt yuv420p -an build/Opening.mp4
```

### 图鉴终章预览

运行 `bash build.sh` 后，在仓库根目录执行以下命令。独立进程使用临时场景，不读取或写入用户图鉴。点「回到小镇」后预览进程退出。

```bash
build/WinterDock.app/Contents/MacOS/WinterDock --journal-finale-preview
```

离屏工具使用仓库里的模拟桌面。数字参数为 30 fps 下从演出开始计算的帧号。视频在首尾各留一秒日常画面，在合影处停留两秒。若以 `--previews` 构建并运行过原生自检，视频也会使用 `work/renders/` 中的操作区快照。

```bash
bash tools/build-preview.sh journal-preview
build/journal-preview 43 82 108 210 282 401 430 513 580
build/journal-preview --wallpaper
build/journal-preview | ffmpeg -f rawvideo -pixel_format rgba -video_size 1920x1080 \
  -framerate 30 -i pipe:0 -vf scale=out_color_matrix=bt709 -c:v libx264 -crf 14 \
  -pix_fmt yuv420p -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
  -movflags +faststart -an work/journal-finale/WinterDock-Journal-Finale.mp4
```

## 打包与验收

准备 Xcode、macOS 26 或更新的 SDK 和 Python 3。首次打包时脚本会在 `build/finder-layout-env` 安装[布局依赖](../packaging/finder-requirements.txt)，可能需要联网。

| 命令 | 用途 |
| --- | --- |
| `bash package.sh` | 运行回归测试，构建 Apple 芯片和 Intel 通用应用，生成并校验 DMG |
| `bash package.sh --native-check` | 额外检查原生界面和输入，需要已解锁的桌面 |
| `bash package.sh --verify` | 复核当前版本的已有 DMG |
| `bash package.sh --replace` | 重打尚未分发的同一构建，校验通过后替换本地同名文件 |

版本号和构建号以 [Resources/Info.plist](../Resources/Info.plist) 为准。发布新版本时更新 `CFBundleShortVersionString` 和 README 标题，递增 `CFBundleVersion`。构建号跨版本递增，不能复用已分发的编号。仅打包当前版本时沿用原编号。

成品为 `outputs/WinterDock-<版本号>.dmg`，卷名为 `WinterDock <版本号>`。脚本检查双架构、签名、访达布局和应用程序链接。交付时记录提交、版本、构建号、SHA-256 和验证结果，并注明临时签名、未经 Apple 公证。DMG 不提交到 Git。

安装盘只显示 WinterDock.app、「应用程序」和「打开小镇」。后两者分别链接到 `/Applications` 和 `/Applications/WinterDock.app`。先复制再启动，避免打开旧版本。构建机无需预装应用。维护 [FinderGuide.swift](../packaging/FinderGuide.swift) 和 [finder_layout.py](../packaging/finder_layout.py) 后，打开成品确认箭头指向右侧「应用程序」，「打开小镇」在其下方，四步说明完整可见。指引直接放在背景中，不附 PDF。

## GitHub 下载入口

「关于」中的地址统一由 [AppIdentity](../Sources/App/ReleaseUpdates.swift) 定义。手动和自动检查通过 HEAD 请求读取 `/releases/latest` 跳转后的标签，只有当前仓库的正式版地址和规范的 `vX.Y.Z` 版本号会生效。点击「下载新版本」时，默认浏览器直接访问所示版本的 `/releases/download/vX.Y.Z/WinterDock-X.Y.Z.dmg`。

项目主页、历史版本和测试构建分别使用仓库根地址、`/releases` 和 `/actions/workflows/dmg.yml`。右键点「历史版本」可打开测试构建。仓库迁移时同步更新应用和 README 的地址。

## 发布步骤

[GitHub Actions 工作流](../.github/workflows/dmg.yml) 只为主线出包。推送到 `main` 或在 Actions 选择 `main` 手动运行时，脚本生成 DMG，产物保留 14 天。其他分支和 PR 不出包。

1. 确认要发布的提交已合入 `main`，对应的自动构建成功。本地切到干净、已同步的 `main`，确认版本标签尚未使用。
2. 确定要正式发布后，执行以下命令。**推送匹配的版本标签会自动创建 Release 并上传 DMG。**

```bash
version=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
git tag -a "v$version" -m "WinterDock $version" HEAD &&
  git push origin "refs/tags/v$version"
```

3. 工作流发布后会核对 GitHub 上的安装包名称、上传状态和 SHA-256。打开[最新版](https://github.com/lovingyf/WinterDock/releases/latest)，核对提交和构建号。匿名下载后运行 `shasum -a 256 WinterDock-*.dmg` 比对文件摘要。

工作流跳过不在 `origin/main` 历史中的标签。主线上的 `vX.Y.Z` 标签与被标记提交的版本不一致时会报错，其他格式的主线标签只生成构建产物。发布前会再次核对标签提交和 DMG 的 SHA-256。保留已发布标签和附件。若上传中断，先检查同名草稿再重试。
