# Eave

**中文** · [English](README.en.md)

Eave 是一个原生 macOS 应用，把屏幕顶部的刘海变成一个小型控制中心：正在播放的歌曲和歌词、能置顶和分组的剪贴板、系统状态、今天的天气和日程，都在鼠标一移就能看到的地方。没有刘海的 Mac 上，它显示在主屏幕顶部中间。

## 功能

### 刘海面板

- 鼠标移到刘海上展开面板，移开自动收起；也可以按 **⌥空格** 打开或关闭，或者把面板钉住不收起。
- 面板收起时，刘海两侧会显示正在发生的事：正在播放的歌、计时器的剩余时间等。
- 调音量、亮度，插拔电源、电量偏低，蓝牙耳机连上或断开，切歌时，刘海会弹出一个小提示。

### 正在播放与歌词

- 每个正在出声的应用各有一张卡片，显示封面、歌名、歌手和进度，可以播放、暂停、切歌、拖动进度。几个应用同时出声时，每张卡片的信息互不干扰。
- 媒体页显示当前唱到的那句歌词。歌词按歌名、歌手和时长，从 LRCLIB、网易云音乐、QQ 音乐查找，并会跳过翻唱和同名歌曲。
- 接了外接显示器时，可以让当前那句歌词显示在其他屏幕的菜单栏中间。
- 歌词比歌声早或晚时，可以在设置里前后微调 3 秒。

### 剪贴板

- 记住最近 500 条复制的内容，包括复制的文件。按 **⌥⌘V** 打开侧边栏，可以翻页、搜索，点一下就复制。
- 常用的内容可以置顶，之后用 **⌥⌘1** 到 **⌥⌘9** 直接粘贴到当前应用。
- 几条内容可以组成一个“粘贴组”，比如姓名、电话、地址。每按一次 **⌥⌘0** 就粘贴组里的下一条；要往表格里填，可以选“填一行”或“填一列”，粘贴一次就从左到右或从上到下填满。组可以起名字，内容长的可以展开预览。
- 默认不记录看起来是密码、密钥的文本，以及私钥和银行卡号。

### 收起菜单栏图标（macOS 27）

- 把其他应用的菜单栏图标收起来，菜单栏只留时钟、Wi‑Fi、电池和控制中心。
- 鼠标移到菜单栏右侧停一下，图标就会展开；离开 3 秒后自动收起。打开着某个图标的菜单时不会收起。也可以设置一个快捷键来展开或收起。
- 想一直看到的应用可以设为常驻，输入法和搜索这两个系统图标也可以。
- 关掉这个功能或退出 Eave，所有图标立刻恢复。不需要额外授权。

### 其他模块

- **状态**：CPU、内存、网络、磁盘、电池，以及能读到时的温度。
- **今日**：日期、当地天气和接下来的日程。
- **计时器**：倒计时，结束时发通知。
- **文件暂存**：把文件拖进来暂时放着，需要时再拖出去或在访达里显示。
- **颜色**（默认关闭）：从屏幕上任意位置取色，保留取色历史，一点就复制色值。

面板里显示哪些模块、按什么顺序，以及面板的大小、展开的灵敏度，都可以在设置里调整。界面支持中文和英文。

## 安装

1. 到 [Releases](https://github.com/Css-kill/eave/releases/latest) 下载最新的 `Eave.dmg`。
2. 打开它，把 Eave 拖进「应用程序」文件夹。
3. 第一次打开时 macOS 会拦下它，因为这个版本还没有经过苹果公证。到 **系统设置 › 隐私与安全性**，在页面下方点 **仍要打开**，之后就能正常使用。

系统要求：macOS 14 或更新；收起菜单栏图标需要 macOS 27。

Eave 会自己检查新版本，有更新时在设置里提示。

## 权限

只有用到某个功能时，Eave 才会请求对应的权限：

| 权限 | 用途 |
| --- | --- |
| 辅助功能 | 用快捷键粘贴。只针对你要粘贴进去的那个应用申请，不会要求“全部应用”。 |
| 日历 | 在「今日」里显示接下来的日程。 |
| 定位 | 在「今日」里显示当地天气。 |
| 蓝牙 | 蓝牙设备连上或断开时弹出提示。 |
| 自动化 | 从媒体页控制支持的播放器和浏览器。 |

## 隐私

剪贴板历史、设置和暂存的文件都只保存在你的 Mac 上。Eave 只在下面几种情况联网：

- 天气：从 [Open-Meteo](https://open-meteo.com) 和 [MET Norway](https://api.met.no) 获取；
- 歌词：从 LRCLIB、网易云音乐、QQ 音乐查找，只发送歌名、歌手和时长；
- 检查更新：读取本仓库 Releases 里的更新清单。

## 已知限制

部分功能用到了 macOS 的私有接口，苹果随时可能在系统更新里改掉它们。也因为这个原因，Eave 不能上架 Mac App Store。

- **正在播放** 读取私有的 MediaRemote 框架。从 macOS 15.4 起，只有苹果签名的程序能读取它，所以 Eave 把一个小的辅助库加载进系统自带的 `/usr/bin/perl` 里运行。这个做法来自 [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter)。
- **收起菜单栏图标** 使用私有的 MenuBarClientCore 框架，和 [Hidden Bar](https://github.com/dwarvesf/hidden) 在 macOS 27 上的做法相同。收起期间，系统也会藏起专注模式、正在播放等部分自带图标；没有装在「应用程序」文件夹里的应用无法设为常驻。
- **温度** 直接从 SMC 读取。
- 网易云音乐和 QQ 音乐的歌词来自它们的非公开网页接口，可能随时失效。

## 从源码构建

需要 Swift 6 工具链（Xcode 16 或更新）。

```bash
git clone https://github.com/Css-kill/eave.git
cd eave
swift test
./script/build_and_run.sh --verify
```

脚本会编译程序，打包成 `dist/Eave.app` 并启动，然后检查它确实在运行。

macOS 的权限是跟着应用的签名走的。用临时签名的话，每次重新编译后辅助功能等权限都会失效。先创建一个本地开发证书就能避免：

```bash
./script/create_dev_certificate.sh
./script/build_and_run.sh --verify
```

设置了 `SIGN_IDENTITY` 时，构建脚本会用它签名；没设置时，用上面创建的 `Notch Hub Dev` 证书；两者都没有时，就用临时签名。

打包和发布：

```bash
VERSION=0.1.0 BUILD_NUMBER=1 ./script/package_dmg.sh
./script/validate_distribution.sh
./script/smoke_install_from_dmg.sh
```

要用 Developer ID 签名并公证，设置 `SIGN_IDENTITY="Developer ID Application: …"` 和 `NOTARY_PROFILE=<notarytool 配置名>`。完整步骤见 [docs/RELEASE.md](docs/RELEASE.md)。

## 支持作者

Eave 免费开源。如果它帮到了你，可以[请作者喝杯咖啡](https://buy.stripe.com/6oU9AS6nSbMR9am47I5AQ00)：每份 3 美元，可以选份数，用银行卡、Apple Pay 等付款，由 Stripe 处理。付款页上的收款方名称是 Evalkite。

给仓库点个 Star、提 Issue 反馈问题，同样是很大的支持。

## 致谢

Eave 是从头写的，过程中参考了这些项目的思路：

- [Atoll](https://github.com/Ebullioscopic/Atoll) 和 [boring.notch](https://github.com/TheBoredTeam/boring.notch)：macOS 上的刘海工具；
- [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter)：在 macOS 15.4 及以后读取 MediaRemote；
- [Hidden Bar](https://github.com/dwarvesf/hidden)：隐藏菜单栏图标；
- [LRCLIB](https://lrclib.net)：开放的歌词库。

## 许可证

[MIT](LICENSE)
