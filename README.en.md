# Eave

[中文](README.md) · **English**

Eave is a native macOS app that turns the notch into a small command center: what's playing and its lyrics, a clipboard you can pin and group, system stats, and today's weather and calendar, all one pointer move away. On Macs without a notch it sits at the top of the main display.

## Features

### The notch panel

- Move the pointer onto the notch to open the panel; it closes when you move away. Press **⌥Space** to open or close it, or pin it open.
- While the panel is closed, the sides of the notch show what is going on, such as the song playing or the time left on a timer.
- Changing the volume or brightness, plugging in power, a low battery, a Bluetooth headset connecting or disconnecting, and a song change each show a small notice from the notch.

### Now playing and lyrics

- Each app that is playing gets its own card with artwork, title, artist and progress, and you can play, pause, skip and scrub. With several apps playing, their cards stay separate.
- The media page shows the line being sung. Lyrics are looked up by title, artist and length on LRCLIB, NetEase Cloud Music and QQ Music, skipping covers and same-named songs.
- With an external display, the current line can show in the middle of other displays' menu bars.
- If lyrics run early or late, shift them by up to 3 seconds in Settings.

### Clipboard

- Keeps the last 500 things you copied, files included. Press **⌥⌘V** to open the sidebar, page through it and search; one click copies an entry.
- Pin the entries you use often and paste them into the current app with **⌥⌘1** to **⌥⌘9**.
- Put several entries into a group, such as a name, phone number and address. Each press of **⌥⌘0** pastes the group's next entry. To fill a spreadsheet, choose Across a row or Down a column and paste once to fill it left to right or top to bottom. Groups can be named, and long entries can be expanded to preview.
- By default, text that looks like a password or key, private keys and card numbers are not recorded.

### Tuck away menu bar icons (macOS 27)

- Tuck away other apps' menu bar icons, leaving the clock, Wi‑Fi, battery and Control Center.
- Rest the pointer on the right of the menu bar to show them; they tuck away 3 seconds after it leaves, never while one of their menus is open. A shortcut can show or tuck them away too.
- Keep the apps you want to see always shown, including macOS's input menu and Search.
- Turning it off or quitting Eave brings every icon back at once. No extra permission is needed.

### More modules

- **Stats**: CPU, memory, network, disk, battery, and temperature where it can be read.
- **Today**: the date, local weather and upcoming events.
- **Timer**: a countdown that notifies you when it ends.
- **File shelf**: drop files in to keep them handy, then drag them out or show them in Finder.
- **Color** (off by default): pick a color anywhere on screen, keep a history and copy its value with one click.

Choose which modules the panel shows and in what order, and adjust the panel's size and how readily it opens, in Settings. The interface is in English and Chinese.

## Install

1. Download the latest `Eave.dmg` from [Releases](https://github.com/Css-kill/eave/releases/latest).
2. Open it and drag Eave into Applications.
3. macOS blocks the first launch because this build is not notarized by Apple yet. Go to **System Settings › Privacy & Security** and click **Open Anyway** near the bottom. After that it opens normally.

Requires macOS 14 or later. Tucking away menu bar icons needs macOS 27.

Eave checks for new versions itself and shows an update in Settings when there is one.

## Permissions

Eave asks for a permission only when you use the feature that needs it:

| Permission | Used for |
| --- | --- |
| Accessibility | Pasting with shortcuts. Requested for the app you paste into, never for all apps. |
| Calendars | Upcoming events in Today. |
| Location | Local weather in Today. |
| Bluetooth | A notice when a Bluetooth device connects or disconnects. |
| Automation | Controlling supported players and browsers from the media page. |

## Privacy

Clipboard history, settings and shelved files stay on your Mac. Eave goes online only for:

- weather, from [Open-Meteo](https://open-meteo.com) and [MET Norway](https://api.met.no);
- lyrics, from LRCLIB, NetEase Cloud Music and QQ Music, sending only the title, artist and length;
- update checks, reading the manifest in this repository's Releases.

## Known limits

Some features use private macOS interfaces, which Apple can change in any update. For the same reason Eave cannot be distributed through the Mac App Store.

- **Now playing** reads the private MediaRemote framework. Since macOS 15.4 only Apple-signed binaries may read it, so Eave runs a small helper library inside the system's `/usr/bin/perl`, an approach from [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter).
- **Tucking away menu bar icons** uses the private MenuBarClientCore framework, as [Hidden Bar](https://github.com/dwarvesf/hidden) does on macOS 27. While icons are tucked away, macOS also hides some of its own, such as Focus and Now Playing, and apps installed outside Applications cannot be kept shown.
- **Temperature** is read straight from the SMC.
- Lyrics from NetEase Cloud Music and QQ Music come from their unofficial web interfaces and may stop working at any time.

## Build from source

Needs a Swift 6 toolchain (Xcode 16 or later).

```bash
git clone https://github.com/Css-kill/eave.git
cd eave
swift test
./script/build_and_run.sh --verify
```

The script builds the app into `dist/Eave.app`, launches it and checks that it is running.

macOS ties permissions to the app's signature. With ad-hoc signing, permissions such as Accessibility are lost after every rebuild. Create a local development certificate once to avoid that:

```bash
./script/create_dev_certificate.sh
./script/build_and_run.sh --verify
```

The build script signs with `SIGN_IDENTITY` when it is set, otherwise with the `Notch Hub Dev` certificate created above, otherwise ad hoc.

Package and release:

```bash
VERSION=0.1.0 BUILD_NUMBER=1 ./script/package_dmg.sh
./script/validate_distribution.sh
./script/smoke_install_from_dmg.sh
```

To sign with Developer ID and notarize, set `SIGN_IDENTITY="Developer ID Application: …"` and `NOTARY_PROFILE=<notarytool profile>`. See [docs/RELEASE.md](docs/RELEASE.md) for every step.

## Support

Eave is free and open source. If it helps you, you can [buy the author a coffee](https://buy.stripe.com/6oU9AS6nSbMR9am47I5AQ00): $3 each, pick as many as you like, and pay by card, Apple Pay and more through Stripe. The payee shown on the checkout page is Evalkite.

Starring the repo and reporting issues help a lot too.

## Acknowledgements

Eave was written from scratch, with ideas learned from these projects:

- [Atoll](https://github.com/Ebullioscopic/Atoll) and [boring.notch](https://github.com/TheBoredTeam/boring.notch), notch utilities for macOS;
- [mediaremote-adapter](https://github.com/ungive/mediaremote-adapter), for reading MediaRemote on macOS 15.4 and later;
- [Hidden Bar](https://github.com/dwarvesf/hidden), for hiding menu bar icons;
- [LRCLIB](https://lrclib.net), an open lyrics database.

## License

[MIT](LICENSE)
