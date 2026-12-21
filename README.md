<div align="center">
  <img src="docs/icon-1024.png" width="112" height="112" alt="Gilak app icon">
  <h1>Gilak</h1>
  <p><strong>Keyboard layout memory for macOS</strong></p>
  <p>Switch apps, windows, and web chats. Gilak brings back the keyboard layout you used there.</p>
  <p><a href="docs/assets/website-preview.webp">Website preview</a> · <a href="#quick-start">Quick start</a> · <a href="docs/SETUP.md">Setup &amp; troubleshooting</a></p>
</div>

![Gilak Overview showing a saved Georgian layout for a Telegram chat](docs/assets/overview.webp)

## What Gilak remembers

| Context | Example |
| --- | --- |
| Web page or chat | Use Georgian in one Telegram Web chat and Russian in another. Each chat can have its own layout, shared between the browser and an installed Telegram Web app when both expose the same URL. |
| Open window | Use two different layouts for two open Terminal windows. |
| App | Start a new window with the app’s last native layout, or keep one layout per app with limited access. |

Change the input source with the standard macOS shortcut or input menu. Gilak learns your choice and restores it when you return. The menu bar shows the active layout and lets you pause monitoring. Open **Layout Rules** to search, change, or forget a rule.

## Quick start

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

Rules are stored in `~/Library/Application Support/Gilak/state.json`. A rule can include a window title or browser URL. Gilak has no networking, analytics, accounts, or keystroke logging. It skips recognized private browser windows and keeps no activity history. You can remove individual rules or clear them all from the app.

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
