# Eave

A native macOS app that turns the notch into a small command center: now playing with lyrics, a clipboard you can pin and group, system stats, today's weather and calendar, a timer and a file shelf. On Macs without a notch it sits at the top of the main display.

Eave 是一个原生 macOS 刘海工具：正在播放与歌词、可置顶和分组的剪贴板、系统状态、今日天气与日程、计时器、文件暂存，以及收起菜单栏图标。没有刘海的 Mac 上，它显示在主屏幕顶部中间。

## Features

- **Now playing**: one card per app that is playing, with artwork, progress and controls. Lyrics are shown on the media page, and the current line can appear in the menu bar of other displays.
- **Clipboard**: keeps 500 entries, including copied files, in a sidebar you can page through. Pin entries and paste them with ⌥⌘1–9. Group entries and paste a group at once, or fill it in line by line.
- **Menu bar**: tuck away other apps' menu bar icons (macOS 27). Rest the pointer on the right of the menu bar to show them. Choose apps, and macOS's input menu or Search, whose icons always stay.
- **System**: CPU, memory, network, disk and battery, plus HUDs for volume, brightness, Bluetooth and power.
- **Today**: local weather and upcoming calendar events.
- **Timer** and **file shelf**.

## Requirements

- macOS 14 or later. Tucking away menu bar icons needs macOS 27.
- Swift 6 toolchain (Xcode 16 or later) to build.

## Build and run

```bash
swift test
./script/build_and_run.sh --verify
```

The script builds the SwiftPM executable, puts it in `dist/Eave.app`, launches it as an app bundle and checks that it is running.

### Development signing

macOS ties permissions to the bundle ID and signing identity. Without a stable identity, permissions such as Accessibility reset on every build. Create a local development certificate once:

```bash
./script/create_dev_certificate.sh
./script/build_and_run.sh --verify
```

The build script signs with `SIGN_IDENTITY` when it is set, otherwise with the `Notch Hub Dev` identity created above when it exists, otherwise ad hoc.

### Packaging

```bash
VERSION=0.1.0 BUILD_NUMBER=1 ./script/package_dmg.sh
./script/validate_distribution.sh
./script/smoke_install_from_dmg.sh
```

Set `SIGN_IDENTITY="Developer ID Application: …"` and `NOTARY_PROFILE=<notarytool profile>` to sign with Developer ID and notarize. See [docs/RELEASE.md](docs/RELEASE.md).

## Permissions

Eave asks only when a feature needs it:

- **Accessibility**, for pasting with shortcuts. It is requested for the app you paste into, never for all apps.
- **Calendars**, for upcoming events.
- **Location**, for local weather.
- **Bluetooth**, for the Bluetooth HUD.
- **Automation**, for controlling supported media apps and browsers from the media page.

## Privacy

Clipboard history, settings and the file shelf stay on your Mac. Eave connects to the network only for:

- weather, from [Open-Meteo](https://open-meteo.com) and [MET Norway](https://api.met.no);
- lyrics, from LRCLIB, NetEase Cloud Music and QQ Music, sending only the song title, artist and length;
- update checks, from this repository's releases.

## How it works, and its limits

Some features rely on private macOS interfaces, which Apple can change in any update. For the same reason Eave cannot be distributed through the Mac App Store.

- **Now playing** uses the private MediaRemote framework. Since macOS 15.4 only Apple-signed binaries may read it, so Eave loads a small helper library into `/usr/bin/perl`, the approach introduced by [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter).
- **Tucking away menu bar icons** uses the private MenuBarClientCore framework, as [Hidden Bar](https://github.com/dwarvesf/hidden) does on macOS 27.
- **CPU temperature** is read from the SMC.

Lyrics from NetEase Cloud Music and QQ Music come from their unofficial web interfaces and may stop working at any time.

## Acknowledgements

Eave was written from scratch, with ideas learned from these projects:

- [Atoll](https://github.com/Ebullioscopic/Atoll) and [boring.notch](https://github.com/TheBoredTeam/boring.notch), notch utilities for macOS
- [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter), for reading MediaRemote on macOS 15.4 and later
- [Hidden Bar](https://github.com/dwarvesf/hidden), for hiding menu bar icons
- [LRCLIB](https://lrclib.net), for open lyrics

## License

[MIT](LICENSE)
