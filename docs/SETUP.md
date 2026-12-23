# Gilak setup and troubleshooting

## Install

1. Download [`Gilak-1.0.5-macos-arm64.zip`](https://github.com/alexandrius/gilak/releases/download/v1.0.5/Gilak-1.0.5-macos-arm64.zip) for Apple Silicon Macs running macOS 14 or later.
2. Unzip the download, move `Gilak.app` to **Applications**, and open it once.
3. Gilak is signed and unnotarized. If macOS blocks the first launch, open **System Settings › Privacy & Security**, scroll to **Security**, and click **Open Anyway** for Gilak. Confirm when prompted. [Apple’s first-launch instructions](https://support.apple.com/en-us/102445)

On Intel Macs, build from source with `make app`.

## Window and web access

Gilak uses macOS Accessibility APIs to identify the focused window and read the document URL exposed by a browser. App-level layout memory is available before you grant access.

1. Launch the installed copy of Gilak and click **Set Up Access**. Gilak opens System Settings and places a floating guide beside it. In Gilak’s Settings, **Manage Access…** opens the guide again.
2. In **System Settings › Privacy & Security**, open the pane shown in the helper.

   | macOS | Pane |
   | --- | --- |
   | 27.3 and later | System & App Protection Override |
   | 27.0–27.2 | Device Control and Data Access |
   | 14–26 | Accessibility |

3. Follow the arrow to System Settings and drag the **Gilak.app** icon into the app list. You can also click **+** in the list and choose Gilak from **Applications**.
4. On macOS 27.3 and later, select **Choose Apps**, pick the apps that should get separate window or chat rules, and click **Done**. For Telegram Web, add both your browser and the installed web app if you use both. In the earlier panes, turn on Gilak in the list.
5. Switch to another app once and check Gilak’s Overview.

Gilak’s access is limited to the apps you selected when using **Choose Apps**. Other apps use app-level memory. Gilak uses the focused app, its window title and bounds, and the browser’s document URL for context detection. This setup uses a single macOS permission class.

## Set up your layouts

Add your layouts in **System Settings › Keyboard › Input Sources**. Open two contexts, select a different input source in each, and switch back and forth. For example, select Georgian in one Telegram Web chat and Russian in another. The current input source appears in the menu bar. Open **Layout Rules** to see rules by **Web**, **Windows**, or **Apps**.

In **Settings**, you can toggle web and window memory, control the app fallback, change polling speed, set up launch at login, reveal the rule file, or reset rules.

Open **Check for Updates…** from the menu bar to check GitHub Releases. Gilak appears in the Dock while its Settings view is open.

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Overview shows **Limited mode** | Grant access to the copy of Gilak you actually launch. Switch apps after changing the permission. |
| Some apps have one rule on macOS 27.3+ | Add those apps under **Choose Apps** if you want separate window or chat rules. |
| macOS shows a broad data-access confirmation | Go back and select **Choose Apps** to grant access to specific apps. |
| Telegram chats or browser tabs share a rule | Confirm that the active document exposes a distinct URL or chat fragment, and that the browser or web app is allowed in the privacy pane. Tabs with identical normalized URLs share a rule. |
| The layout switches back immediately | Turn off **Automatically switch to a document’s input source** in macOS Keyboard settings if it conflicts with Gilak. |
| A rule’s layout is unavailable | Enable that input source in macOS or select another layout in the rule’s menu. |
| A new native window uses a different layout | Window rules follow open window IDs. New windows can start from the app fallback. |
| Launch at login is awaiting approval | Use **Open Login Items** in Gilak and approve Gilak in **System Settings › General › Login Items**. |

## Rebuilds and migration

A rebuilt ad-hoc signed app may need a fresh permission grant. To keep the identity stable across builds, set `GILAK_SIGN_IDENTITY` to an installed code-signing identity and keep launching the app from the same location.

```sh
GILAK_SIGN_IDENTITY="Your signing identity" make app
```

Gilak retains the KeyContext bundle identifier and migrates legacy KeyContext settings and rules on first launch.
