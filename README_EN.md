# NetworkBar

![Platform](https://img.shields.io/badge/platform-macOS%2013%2B-black) ![Swift](https://img.shields.io/badge/Swift-5.9-orange) ![License](https://img.shields.io/badge/license-MIT-blue)

A lightweight macOS menu bar network monitor: real-time download/upload rates in the status bar, plus a dashboard of up to 24 hours of speed history. Native Swift + AppKit/SwiftUI, zero third-party dependencies.

[中文说明](README.md)

## Features

- Real-time ↓ download / ↑ upload rates in the menu bar, refreshed every second
- **Dashboard** in the settings window: line chart of the last 24h of network speed
  - Two curves (download/upload); hover anywhere to inspect values
  - The time window auto-expands while data accumulates, and locks to 24h once full
    (aggregated into ~7.2-minute averages)
  - History older than 24h is pruned automatically
- Launch at login (via SMAppService)
- Counts only physical interfaces (`en*`), excluding loopback, VPN (utun), and
  internet-sharing virtual interfaces to avoid double counting
- Fully offline: no network requests, collects no data

## Screenshots

![Dashboard - light](docs/screenshot-light.png)

![Dashboard - dark](docs/screenshot-dark.png)

![Early stage](docs/screenshot-recent.png)

## Build & Run

Requires macOS 13+ and Swift 5.9+ (Xcode Command Line Tools suffice).

```bash
./scripts/make_app.sh       # build (release) and bundle build/NetworkBar.app
open build/NetworkBar.app   # launch; speed appears in the menu bar
```

Menu bar context menu: About / Settings (`⌘,`) / Quit.

## How it works

- **Sampling**: reads the route socket (`NET_RT_IFINFO2`, the same source as
  `netstat -ib`) once per second; interface names come from `getifaddrs`, matched by
  interface index; byte counters are summed only over `en*` interfaces in the UP state.
- **Counter wraparound**: the kernel truncates `ifi_ibytes` to 32 bits in IFINFO2
  messages, so rates are computed from deltas mod 2³² (per-second traffic is far below
  4GB, so the modular delta always equals the true increment).
- **Dashboard**: samples live in memory only (up to 86,400 entries × 24B ≈ 2MB) and are
  aggregated into 200 buckets for rendering; the display window grows from the first
  sample up to the full 24h.
- **Privacy**: no network access, no user data read or written, no sandbox or special
  permissions required.

## Project layout

```
Sources/NetworkBar/
├── main.swift           # app entry (accessory, no Dock icon)
├── AppDelegate.swift    # status bar rendering, sampling loop, settings window
├── NetworkStats.swift   # route socket sampling
├── SpeedHistory.swift   # 24h sample store with auto-pruning
├── DashboardView.swift  # dashboard line chart (Swift Charts)
├── SettingsView.swift   # settings UI
├── SpeedFormatter.swift # rate formatting
scripts/
├── make_app.sh          # build and bundle the .app (icon + signing)
└── make_icon.swift      # regenerate the app icon
```

## Debugging

```bash
NETWORKBAR_DEBUG=1 build/NetworkBar.app/Contents/MacOS/NetworkBar   # print samples every second
swift scripts/make_icon.swift Resources/AppIcon.icns                # regenerate the icon
```

## License

[MIT](LICENSE)
