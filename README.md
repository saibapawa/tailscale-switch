# Tailscale Switch

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A Mac desktop widget that turns Tailscale on and off with one click.

| Connected | Not connected |
|:---:|:---:|
| ![Connected, small and medium](docs/images/connected.png) | ![Not connected, small and medium](docs/images/disconnected.png) |

Unofficial: not made by, affiliated with or endorsed by Tailscale Inc. Tailscale is their trademark.

## What you need

- macOS 26 or later.
- The **Standalone** version of Tailscale, [downloaded from tailscale.com](https://tailscale.com/download/mac).
  The Mac App Store version isn't supported.
- A Mac account that's an administrator. Tailscale only lets administrators' apps control it this way.
- Xcode (free, from the App Store; open it once so it can finish installing) and
  [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`.

## Install

1. Click the green **Code** button, then **Download ZIP**, and open the ZIP.
2. In Terminal, type `cd `, drag the folder in, and press Return.
3. Run `./build.sh install`. The app opens when it's done.
4. Right-click the desktop, choose **Edit Widgets**, and search for Tailscale Switch.

If the widget doesn't show up, sign the app with your own free or paid Apple developer team:
`TEAM_ID=ABCDE12345 ./build.sh install`.

To update the widget when you connect from Tailscale's own menu, turn on **Keep the widget in sync**
in the app. Otherwise it catches up within about 15 minutes.

## Privacy

The app only talks to Tailscale on your own Mac (`127.0.0.1`), the same way Tailscale's own tools do.
It reads whether you're connected and changes only that setting. It never reads your devices, and
saves and sends nothing.

That local connection isn't a public API, so a Tailscale update could break the widget.

## How it works

- `Shared/` talks to Tailscale and draws the card. Colors are in `Palette` in `TailscaleCard.swift`.
- `Widget/` the widget; the switch runs inside it.
- `App/` previews the card and can keep the widget in sync.

See [CONTRIBUTING.md](CONTRIBUTING.md) to help out. Released under the [MIT license](LICENSE).
