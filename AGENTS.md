# WinterDock 开发约定

始终使用中文回复。目录分工见 [README 的仓库结构](README.md#仓库结构)，打包规范见 [README 的版本与 DMG 打包规范](README.md#版本与-dmg-打包规范)。

研发提案、早期原型、内部验收记录和调试输出留在本地 `work/`。README 引用的演示保存在 `outputs/`。

## 构建与交付

- 本机开发用 `bash build.sh`，逻辑和渲染回归用 `bash test.sh`。
- 用户要求打包、出安装包或交付版本时，在仓库根目录统一运行 `bash package.sh`。有已解锁的桌面且需要原生自检时运行 `bash package.sh --native-check`。不要手工调用磁盘映像工具或将旧的 .app 压缩成 ZIP 交付。
- 以 `Resources/Info.plist` 为准。新版本同步更新版本号、递增构建号和 README 标题。只要求打包当前版本时沿用现有编号。同名包可以先用 `bash package.sh --verify` 复核。确实要重打本地同一构建时使用 `--replace`，已分发的构建号不得复用。
- 统一输出 `outputs/WinterDock-<版本号>.dmg`，卷名为 `WinterDock <版本号>`。构建号保留在应用内，不给文件名加架构或预览后缀。
- 安装盘只显示 `WinterDock.app`、指向 `/Applications` 的 `Applications` 和指向 `/Applications/WinterDock.app` 的「打开小镇」。安装指引直接显示在访达背景中，禁止生成或附带 PDF。修改指引时维护 `packaging/FinderGuide.swift` 和 `packaging/finder_layout.py`，打开成品检查箭头是否指向右侧「应用程序」、「打开小镇」是否在文件夹下方、四步说明是否一屏可见。校验快捷方式时检查链接本身，不要求构建机已安装应用。
- 打包失败时修复原因并重新运行脚本。交付时附 DMG 路径、版本、构建号、SHA-256、实际验证结果及签名状态。当前使用本地临时签名，未经 Apple 公证。不得关闭系统安全保护或修改用户的安全设置。
- 本地 DMG 留在 `outputs/`，不提交安装包。未经明确要求，不主动推送代码、创建标签或发布 Release。

## GitHub 自动打包与发布

- 只允许 `main` 分支出包。推送到 `main` 或手动选择 `main` 运行 [工作流](.github/workflows/dmg.yml) 时执行 `bash package.sh`。推送标签时必须先验证目标提交在 `origin/main` 历史中。不得为其他分支或未合并的标签出包。
- 默认在 `macos-26-intel` 上构建。若该机型排队超时，可以将仓库 Actions 变量 `WINTERDOCK_RUNNER` 设为 `macos-26`，切换至 Apple 芯片构建机。两种机型均须通过双架构校验。
- 推送或手动构建 `main` 时，DMG 存为 Actions 产物，保留 14 天。指向 `main` 历史的其他标签也可生成 Actions 产物。
- 正式发布使用与被标记提交的 `Resources/Info.plist` 一致的 `vX.Y.Z` 标签。先确认主分支构建成功，再按 [README](README.md#github-自动打包) 推送新标签。通过回归测试、双架构构建和 DMG 校验后，工作流自动发布 Release 并附上 DMG。发布任务再次核对标签提交和产物的 SHA-256，并在发布后核对 GitHub 上的安装包名称、上传状态和 SHA-256。
- 交付时附运行或 Release 链接、提交和校验信息。修改触发条件、打包、发布步骤或保留期时，同步更新 README 和本文件。
