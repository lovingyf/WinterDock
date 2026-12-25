# 冬日小镇 WinterDock 0.30.0

WinterDock 是一款 macOS 菜单栏应用，在 Dock 上沿铺一条雪道。企鹅在冰面钓鱼，小熊开着列车送礼物，橘猫有时会搭个便车。

![「阖家欢」场景预览，圣诞老人的雪橇和礼物列车停在 Dock 上方](outputs/WinterDock-0.8.1-Reunion.png)

**macOS 13 及以上** · Apple 芯片与 Intel · [玩法指南](docs/PLAY.md) · [隐私说明](PRIVACY.md) · [从源码构建](#编译与验证)

## 小镇里有什么

- **伙伴日常**　8 位主角可以轮流出场，每位都能单独指定搭档。即使你不操作，它们也会自己觅食、玩耍、打盹。[看伙伴的一天](outputs/Living-Scenes-0.18.mp4)
- **冬日图鉴**　摸摸伙伴、喂点心，或点点小屋，都可能遇见新故事。收齐 32 个伙伴故事、28 个搭档故事和 8 个神秘奇遇，就会迎来「今夜，小镇为你亮灯」。你可以保存纪念图，也可以随时从图鉴底部的金星入口重温。
- **布景与彩蛋**　自己搭配地形、小屋和装饰，或点播[「下班啦」](outputs/WinterDock-0.9-LastTrain.mp4)，看小熊开末班车接大家回家。喜欢上图的「阖家欢」，还可以让它常驻。
- **五款小游戏**　用鼠标或键盘接礼物、找橘猫、堆雪人、跑酷、玩冰壶。每款都有普通和无尽模式，赢得的装饰可以摆回小镇。[查看玩法](docs/PLAY.md#小游戏)
- **智能透明度**　窗口与小镇重叠时，雪景会自动变淡。Dock 图标放大时，可以只淡化图标附近的场景。

## 安装

1. 打开[最新正式版](https://github.com/lovingyf/WinterDock/releases/latest)，在 **Assets** 里下载以 `.dmg` 结尾的安装包。
2. 打开 DMG，把左侧的 WinterDock 拖到右上方的「应用程序」。等复制完成后，双击安装盘里的「打开小镇」。
3. 点击菜单栏的雪花，打开小镇面板。建议将 Dock 固定在屏幕底部并关闭自动隐藏。

安装包使用临时签名，未经 Apple 公证。若系统提示无法验证开发者，请先核对下载来源和 SHA-256，再按 [Apple 指引](https://support.apple.com/zh-cn/102445)操作。若提示文件已损坏或会损害电脑，请停止安装。

安装盘里的「打开小镇」指向 `/Applications/WinterDock.app`。如果改了名称或安装位置，请从实际位置启动。

小镇默认在启动 30 秒后检查更新，成功后每 24 小时检查一次，失败后 1 小时重试。「关于」上的小红点每个新版本只提醒一次。可在「关于」里随时手动检查或关闭自动检查。有新版时，点击「下载新版本」即可通过默认浏览器直接下载安装包。

## 第一次互动

在「日常」选「固定一位」，点「小熊列车」卡片，把「搭档」设为橘猫。等列车停稳，按住 **⌥ Option**，长按橘猫，把它拖到车顶，看看列车开动时会发生什么。

平时按住 ⌥ 点伙伴打招呼，右键点伙伴投喂。松开 ⌥ 就能照常点击下方窗口。小镇无需录屏或辅助功能权限，设置、图鉴和游戏纪录保存在本机。

## 编译与验证

编译需要 Xcode 和 macOS 26 或更新的 SDK。在仓库根目录执行以下命令。

```bash
bash build.sh
open build/WinterDock.app
```

运行 `bash test.sh` 检查逻辑和渲染。原生界面测试与提交要求见[贡献指南](CONTRIBUTING.md)。

## 仓库结构

[Sources](Sources) 存放应用源码，[Resources](Resources) 存放美术素材和版本配置，[Tests](Tests) 存放测试。[工具与目录说明](docs/MAINTENANCE.md#目录与预览)列出了各模块和预览命令。

## 版本与 DMG 打包规范

以 [Info.plist](Resources/Info.plist) 为准。运行 `bash package.sh` 生成 `outputs/WinterDock-<版本号>.dmg`。[打包与验收](docs/MAINTENANCE.md#打包与验收)

### GitHub 自动打包

推送或手动构建 `main` 会在 [Actions](https://github.com/lovingyf/WinterDock/actions/workflows/dmg.yml) 生成保留 14 天的 DMG。默认使用 macOS 26 Intel 构建机，同时编译和校验 Apple 芯片与 Intel 两种架构。正式发布前，先确认主线构建成功，再按[发布步骤](docs/MAINTENANCE.md#发布步骤)推送版本标签。工作流发布后会核对 GitHub 上的安装包名称、上传状态和 SHA-256。

## 许可

作者 [lovingyf](https://github.com/lovingyf)。代码、文档和项目有权授权的自有素材采用 [MIT 许可证](LICENSE)。美术制作使用了 AI 图像生成工具。演示中的系统界面和第三方标识不在授权范围内。
