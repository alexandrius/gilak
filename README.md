<div align="center">
  <img src="docs/icon-1024.png" width="112" height="112" alt="Gilak app icon">
  <h1>Gilak</h1>
  <p><strong>Keyboard layout memory for macOS</strong></p>
  <p>Switch apps, windows, and web chats. Gilak brings back the keyboard layout you used there.</p>
  <p><a href="https://github.com/alexandrius/gilak/releases/latest"><strong>Download</strong></a> · <a href="https://gilak.app">Website</a> · <a href="#build-from-source">Build from source</a> · <a href="docs/SETUP.md">Setup &amp; troubleshooting</a></p>
</div>

![Gilak Overview showing a saved Georgian layout for a Telegram chat](docs/assets/overview.webp)

## What Gilak remembers

| Context | Example |
| --- | --- |
| Web page or chat | Use Georgian in one Telegram Web chat and Russian in another. Each chat can have its own layout, shared between the browser and an installed Telegram Web app when both expose the same URL. |
| Open window | Use two different layouts for two open Terminal windows. |
| App | Start a new window with the app’s last native layout, or keep one layout per app with limited access. |

Change the input source with the standard macOS shortcut or input menu. Gilak learns your choice and restores it when you return. The menu bar shows the active layout and lets you pause monitoring. Open **Layout Rules** to search, change, or forget a rule.

Use **Check for Updates…** in the menu bar or **Updates** in Gilak’s Settings. Gilak appears in the Dock while its Settings view is open.

## Download

[**Download Gilak 1.0.2 for macOS**](https://github.com/alexandrius/gilak/releases/tag/v1.0.2) — Apple Silicon (arm64), macOS 14 or later, ~1.6 MB.

- Direct link: [`Gilak-1.0.2-macos-arm64.zip`](https://github.com/alexandrius/gilak/releases/download/v1.0.2/Gilak-1.0.2-macos-arm64.zip)
- SHA-256: `738f4cc1f8269e9da81e55e1a2e7be855f8a960e5d80f2a3d883f36a3faf4b25` ([checksum file](https://github.com/alexandrius/gilak/releases/download/v1.0.2/Gilak-1.0.2-macos-arm64.zip.sha256))

1. Unzip the download, move `Gilak.app` to **Applications**, and open it once.
2. This is a signed, unnotarized build. If macOS blocks the first launch, go to **System Settings › Privacy & Security**, scroll to **Security**, and click **Open Anyway**. Confirm when prompted.
3. In Gilak, click **Set Up Access**. Drag the Gilak icon from the helper into the app list, or click **+** and choose Gilak. For version-specific steps, see [Setup & troubleshooting](docs/SETUP.md).

Intel Macs can build from source below.

## Build from source

You need **macOS 14 or later**, **Swift 5.10 or later** (Xcode 15.3+), and your preferred input sources enabled under **System Settings › Keyboard › Input Sources**.

```sh
git clone https://github.com/alexandrius/gilak.git
cd gilak
make app
open dist/Gilak.app
```

Use **Set Up Access** or **Grant Access** in Gilak to enable per-window and web memory. The app opens the relevant macOS settings pane. App-level memory works before you grant access. If macOS offers **Choose Apps**, select the apps whose windows or tabs you want Gilak to distinguish. [Setup and troubleshooting](docs/SETUP.md).

Use `make install` to build, install, and launch a copy in `/Applications` (or `~/Applications` if needed). Grant access to the copy you plan to keep using.

## Layout Rules

![Gilak Layout Rules showing sample web and Telegram entries](docs/assets/rules.webp)

Screenshots were rendered from Gilak’s SwiftUI views with sample rules.

Browser tabs are keyed by URL. The rule uses the host, path, and fragment, and ignores the query string. Two tabs with the same normalized URL share a rule. Native window rules are tied to an open window’s ID. A new window can start with the app’s fallback.

## Privacy

Rules are stored in `~/Library/Application Support/Gilak/state.json`. A rule can include a window title or browser URL. **Check for Updates** contacts GitHub for release metadata. Layout memory stays on your Mac, and Gilak has no analytics, accounts, keystroke logging, or activity history. It skips recognized private browser windows. You can remove individual rules or clear them all from the app.

## Development

```sh
swift test
make app
python3 -m http.server 8000 --directory docs
```

Open [localhost:8000](http://localhost:8000) to try the chat demo. Pick a conversation to see its keyboard layout. Autoplay resumes after 30 seconds of inactivity.

- [GilakCore](Sources/GilakCore) contains the memory engine, state machine, URL parser, and persistence.
- [Gilak](Sources/Gilak) contains the macOS system integrations and SwiftUI app.
- [GilakCoreTests](Tests/GilakCoreTests) covers layout selection, URL parsing, and persistence.
- [Design notes](docs/PLAN.md) describe rule precedence and system behavior.
