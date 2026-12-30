<p align="center"><img src="docs/icon.png" width="128" alt="Battery Rings icon"></p>

# Battery Rings

[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

Battery levels of your **iPhone, iPad, AirPods and Mac** as desktop widgets and a menu bar panel on macOS.

[Leer en español](README.es.md)

<p align="center">
  <img src="docs/widgets-light.png" width="380" alt="Widgets in light mode">
  <img src="docs/widgets-dark.png" width="380" alt="Widgets in dark mode">
</p>

## What it does

- **Desktop widgets**, also available in Notification Center:
  - medium: four rings with their percentage;
  - small: four rings in a grid;
  - small: one device of your choice, in large type.
- **Menu bar panel** listing every device, with left, right and case levels for AirPods.
- Rings turn red at 20% or below and show a bolt while charging.
- English and Spanish, following the system language.

<p align="center"><img src="docs/panel.png" width="370" alt="Menu bar panel"></p>

## Where the readings come from

| Device | Source | Notes |
|---|---|---|
| Mac | IOKit power sources (public API) | |
| iPhone, iPad | `MobileDevice.framework` (private) | Over USB or Wi‑Fi. The device must trust this Mac; for Wi‑Fi, turn on "Show this iPhone when on Wi‑Fi" in Finder. |
| AirPods connected to the Mac | Private battery properties of `IOBluetoothDevice` | Exact values. |
| AirPods nearby, not connected | Apple's Bluetooth LE proximity advertisements | 10% steps, only while the case is open or the AirPods are in use. Only models paired with this Mac are shown. |
| Magic Keyboard, Mouse, Trackpad | IORegistry (`BatteryPercent`) | Only while connected. |

Tested on macOS 27 with an iPhone over Wi‑Fi and AirPods Max. The other paths are implemented but have seen less testing.

Not supported: Apple Watch, and accessories that don't report their battery to macOS (most third-party keyboards and mice).

## Requirements

- macOS 14 or later.
- Xcode 16 or later to build.
- An Apple Developer team to sign with. The widgets read the app's data through an App Group, which needs a signed build.

## Build

```bash
git clone https://github.com/Cristopheer96/battery-rings.git
cd battery-rings
cp Config/Local.xcconfig.example Config/Local.xcconfig
```

Set your Team ID in `Config/Local.xcconfig`, then:

```bash
./build.sh
open "build/Battery Rings.app"
```

To add a widget, right-click the desktop, choose **Edit Widgets** and search for "Battery Rings". Widgets only update while the app is running.

## Caveats

- It relies on private Apple frameworks, so a macOS update can break it and it can't be distributed on the Mac App Store.
- There are no prebuilt binaries: build it from source.
- Nearby AirPods readings are approximate. If someone close to you has the same model, the strongest signal wins.

## Project layout

| Path | What |
|---|---|
| `Sources/App` | Menu bar app and the battery sources |
| `Sources/Widgets` | WidgetKit extension |
| `Sources/Shared` | Snapshot the app hands to the widgets |
| `Config` | Info.plist files, entitlements and build settings |
| `Scripts/make-icon.swift` | Draws the app icon in every size |

## License

[MIT](LICENSE). Battery Rings is not affiliated with Apple. iPhone, iPad, AirPods, Mac and macOS are trademarks of Apple Inc.
