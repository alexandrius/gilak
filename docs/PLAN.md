# Gilak — Design & Implementation Plan

## 1. Problem

macOS can remember an input source per app, but it has no concept of:

- per-window layouts inside an app (Terminal window A vs. window B),
- per-web-app state (a Telegram chat, a routed web-app page),
- browser/PWA process boundaries (Chrome, Chrome PWAs such as “Telegram Web”),
- switching layout automatically when any of those contexts becomes active.

Gilak is a SwiftUI menu bar app that locally learns the keyboard layout
for each context as the user switches layouts, and restores it when that context
is focused again.

Primary acceptance scenarios:

1. **Telegram Web**: chat A uses Georgian (`ge`), chat B uses Russian (`ru`).
   Switching between chats changes the macOS input source without any manual
   shortcut.
2. **Native apps**: Terminal is English, Finder is Russian. Focusing either app
   or its window restores the layout remembered for that window.
3. **Chrome / PWAs**: each Chrome window has its own rule, Telegram Web running
   as a Chrome app (`com.google.Chrome.app.*`) works, and web chat rules are
   shared for the same host + route across browsers.
4. **First visit**: a previously unseen window or chat keeps the current layout
   and remembers it; changing the layout once updates that context's rule.
5. **Management**: rules, fallbacks, pause/resume, permissions, reset, and
   launch-at-login are visible and editable in the SwiftUI UI. No activity
   history or usage log is kept.

## 2. Context model

A context snapshot (`FocusContext`) contains:

| Field | Meaning |
| --- | --- |
| `bundleIdentifier`, `appName`, `pid` | Frontmost regular application |
| `windowNumber` | `CGWindowID` of the focused window, matched via AX bounds/title |
| `windowTitle` | Title from the AX focused window |
| `web` | Normalized web-app context extracted from the document URL |
| `capturedAt` | Snapshot timestamp |

### 2.1 Rule keys

Three scopes, from most specific to least specific:

```
web|web.telegram.org|/a#-1001234567890      web app sub-URL rule
window|com.apple.Terminal|48213             per-window rule (bundle + CGWindowID)
app|com.apple.Terminal                      app fallback rule
```

Web rules deliberately do **not** include the browser bundle id: the same
Telegram chat remembers its layout in Chrome, in the installed Telegram Web PWA,
and in another browser.

### 2.2 Web URL normalization

`WebContextParser` canonicalizes `http(s)` URLs to **host + normalized path +
optional `#fragment`**:

- host lowercased, trailing dot removed, leading `www.` removed, port removed;
- path collapses duplicate slashes and removes trailing slashes (except `/`);
- query strings are dropped because they usually carry tracking/session data
  (`utm_*`, tokens, etc.);
- fragment is kept (percent-decoded) because SPAs such as Telegram Web use it
  for chat routing.

Browser-internal pages are also web contexts:

- `chrome://` (and `edge://`, `brave://`, `vivaldi://`, `opera://`, `arc://`,
  `chrome-search://`) URLs are keyed by `scheme://host` + path + fragment.
  `chrome://newtab/` (and equivalent new-tab/`local-ntp` pages) is displayed as
  “Chrome · New Tab”; `chrome://settings/appearance#theme` becomes
  `web|chrome://settings|/appearance#theme`.
- `about:newtab` / `about:home` are accepted as “Firefox · New Tab”.
- Transient/non-document schemes (`about:blank`, `about:srcdoc`, `devtools://`,
  `file://`, `mailto:`, `javascript:`, `data:`, …) are ignored.

For ordinary websites, Chrome tabs are remembered **by URL**. Two tabs with
different URLs (including New Tab vs. a website) get independent rules. Two
tabs with the exact same URL — including two `chrome://newtab/` tabs — share
one rule, because Chrome's Accessibility tree exposes the active document URL
but not a stable per-tab identifier.

Examples:

| Raw URL | Canonical key |
| --- | --- |
| `https://web.telegram.org/a/?foo=bar#-1001234567890` | `web\|web.telegram.org\|/a#-1001234567890` |
| `https://web.telegram.org/k/#123456` | `web\|web.telegram.org\|/k#123456` |
| `https://web.telegram.org/a/#@durov` | `web\|web.telegram.org\|/a#@durov` |
| `https://www.Example.com/docs/?utm=x#intro` | `web\|example.com\|/docs#intro` |
| `https://example.com/` | `web\|example.com\|/` |
| `chrome://newtab/` | `web\|chrome://newtab\|/` |
| `chrome://settings/appearance?x=1#theme` | `web\|chrome://settings\|/appearance#theme` |

Telegram-specific display labels are derived from the fragment:
`#-100…`, `#123…` or `#@username` become “Telegram · chat …”; non-chat pages
remain “Telegram Web …”. Forum topics (`#-100123_42`) remain part of the key.

### 2.3 Context identity

Context switches are detected by:

```
bundleIdentifier | windowNumber (or "app") | webRuleID (or "none")
```

Window title is intentionally excluded so title changes (terminal prompt, song
title, document edits) do not count as a context switch. It is still stored as
metadata and used in UI.

## 3. Rule resolution and learning

Precedence when entering a context:

1. **Web rule** if `rememberWebContexts` is enabled and a rule exists for the
   normalized web context.
2. **Window rule** if `rememberPerWindow` is enabled and a rule exists for the
   `CGWindowID`.
3. **App fallback** if `applyAppFallback` is enabled and an app rule exists.
4. Otherwise: keep the current layout and **learn** it for the context's
   primary scope.

Write policy (when the user changes the layout or a context is first learned):

| Primary scope | Rules written |
| --- | --- |
| Web (URL context, web memory on) | Web rule only |
| Window (no web context or web memory off) | Window rule + app fallback (if app fallback enabled) |
| App (no window id, or per-window memory off) | App rule |

Consequences:

- Chat A's Georgian layout never leaks into Chrome's window/app fallback or
  into chat B.
- A new window of Terminal/Finder starts from the app fallback; changing its
  layout updates that window's rule and the app fallback.
- An unseen Telegram chat uses the window rule (if any), otherwise the app
  fallback, otherwise inherits the current layout and learns it on first visit.
- Web rules shared across browsers still respect window/app rules for pages
  outside Telegram or for hosts without a web rule.

Persistence:

- Only rules: `~/Library/Application Support/Gilak/state.json`
  (`schemaVersion` + `rules`; no activity history, no last-used timestamps).
- Settings: `UserDefaults` key `gilak.settings.v1` (legacy
  `keycontext.settings.v1` is migrated on first load)
- Migration from the previous KeyContext name: `StatePersistence.makeDefault`
  moves `Application Support/KeyContext/state.json` to
  `Application Support/Gilak/state.json` when the new file does not exist, and
  removes the empty legacy directory. The bundle identifier stays
  `com.alex.keycontext` so existing System & App Protection Override grants
  remain valid.
- Writing is atomic JSON; corrupt/missing files fall back to an empty state.
- Legacy `activity` and `lastUsedAt` fields from older state files are ignored
  during decoding and omitted on the next save.
- Window rules stay valid while the window remains alive (including across a
  Gilak restart). After an app relaunches, its new windows receive new
  `CGWindowID`s and start from the persistent app fallback.

## 4. System integration

### 4.1 Keyboard layouts (Carbon TIS)

`KeyboardLayoutService` wraps `TISCreateInputSourceList`,
`TISCopyCurrentKeyboardInputSource`, and `TISSelectInputSource`.

- Only enabled, select-capable keyboard input sources are listed.
- Layout badges/flags are derived from the source id/languages
  (`EN`, `GE`, `RU`, …), while the full localized name is shown in the UI.
- Layout changes are detected through the distributed
  `kTISNotifySelectedKeyboardInputSourceChanged` notification plus the
  polling loop. `TISSelectInputSource` is the only API used to change layouts.
- A keyboard layout must first be installed and enabled in macOS System
  Settings; Gilak does not install layouts.

### 4.2 Focused window and URL (Accessibility API)

`SystemContextProvider` uses:

- `NSWorkspace.shared.frontmostApplication` for the active regular app;
- `AXUIElementCreateApplication` + `AXFocusedWindow` for the focused window;
- `CGWindowListCopyWindowInfo` + AX frame/title matching to obtain the
  window's `CGWindowID` (IoU + title + z-order scoring);
- `AccessibilityURLFinder` to read the loaded document URL.

Without Accessibility permission the provider degrades gracefully to app-level
contexts, so per-app memory still works. The UI shows a “Limited mode” banner
with Grant Access / Open Settings actions, and polls trust status so full mode
activates immediately after permission is granted.

`AccessibilityURLFinder` strategy:

1. Walk from `AXFocusedUIElement` up via `AXParent`, reading `AXURL` on every
   ancestor; choose the **outermost** `http(s)` URL. This handles:
   - Chromium/Electron: document URL on a top-level `AXGroup` or `AXWebArea`;
   - WebKit/Safari: `AXURL` on `AXWebArea`;
   - nested iframes: outermost document wins over an iframe/link URL.
2. Read `AXDocument` / `AXURL` on the focused window.
3. For browser-like apps, BFS the AX tree (depth ≤ 12, ≤ 220 visited nodes):
   - capture `AXURL` on `AXWebArea` or top-level `AXGroup` with an `http(s)`
     URL and do not descend into page content;
   - remember an address bar field (`AXTextField` / `AXComboBox`) as a last
     resort.
4. Priority order: focused-element ancestor `AXURL` → window
   `AXDocument`/`AXURL` → largest URL-bearing web-content container
   (`AXGroup`/`AXWebArea`) → address bar field. If the chosen URL lost a
   `#fragment`, a web-content URL with the same host/path carrying the fragment
   is preferred.
5. All Accessibility queries run on a dedicated serial background queue using
   an immutable `FrontmostAppSnapshot` captured on the main thread. The UI stays
   responsive even if an app's AX server is slow; forced ticks arriving while a
   query is in flight are coalesced into one follow-up query.

Chromium/Electron enable their accessibility trees on demand; the finder sets
`AXEnhancedUserInterface` and `AXManualAccessibility` once per process (and
retries if neither succeeds). Messages have a 250 ms timeout so a hung app
cannot block the UI.

Chrome PWAs (such as the installed “Telegram Web” app) are separate
`NSRunningApplication` processes with bundle ids beginning with
`com.google.Chrome.app.`. They are treated as regular apps, use the same AX
URL extraction, and their web rules match the same `host|route` key as the
browser.

### 4.3 Permission model and macOS 27.3+ guidance

Apple has renamed the Accessibility-API permission several times:

| macOS | Pane | Grant flow |
| --- | --- | --- |
| 14–26 | Accessibility | Toggle Gilak on |
| 27.0–27.2 | Device Control and Data Access | Toggle Gilak on |
| 27.3+ | System & App Protection Override | Add Gilak, then **Choose Apps** (scoped) or **Override System Protections** (broad) |

On macOS 27.3+, non-assistive apps cannot be added to the Accessibility pane.
When Gilak calls `AXIsProcessTrustedWithOptions(prompt: true)` it is
registered under “Recently Requested” (the prompt itself is a no-op), and the
`Privacy_Accessibility` deep link opens System & App Protection Override.

Two grant styles exist:

- **Choose Apps** — grants AX access only to selected target apps. This is the
  recommended path for Gilak. For chosen apps, per-window and URL/chat
  rules work. For unselected apps, AX attribute calls fail (typically
  `kAXErrorAPIDisabled`), and `SystemContextProvider` naturally degrades to an
  app-only context based on `NSWorkspace`, preserving app-level memory.
  Chrome and the installed Telegram Web PWA are separate app bundles and must
  each be added when both should get web-chat rules.
- **Override System Protections** — grants broad AX access to all apps.
  macOS shows a mandatory multi-section warning headed “Read, Change, Delete,
  and Export All Your Data,” illustrating the reachable data using icons of
  installed apps (Messages, Mail, Safari, Calendar, Finder, Terminal, Chrome,
  ChatGPT, Ollama, GPG Keychain, PS Remote Play, Godot, …). That list is a
  generic explanation of what a blanket override could expose, not a list of
  permissions Gilak requests. Gilak has no API usage for reading
  files, messages, email, photos, calendars, or page contents, and never
  records keystrokes.

On macOS 27.3+, `AXIsProcessTrusted()` returns true when partial (Choose Apps)
access exists, so it is treated as “window & web access granted” in the UI.
`PermissionGuidance` centralizes version-aware copy for the dashboard banner,
settings row, setup steps, privacy note, and menu bar action:

- scoped flow (`>= 27.3`): instructs **Choose Apps**, warns against Override
  System Protections and explains the scary warning; lists app-level fallback
  for unselected apps;
- 27.0–27.2: uses “Device Control and Data Access” naming;
- older: uses “Accessibility” naming.

When an unselected app is focused on 27.3+, its context has no window or web
info; the Overview card explicitly tells the user to add that app to the
Choose Apps list rather than claiming permission is missing entirely.

## 5. State machine (`LayoutMemoryController`)

Pure logic, no system calls; all I/O is injected via snapshots and an
`applyLayout` closure, making it unit-testable.

State:

- `activeContext`: currently managed external context, `nil` while Gilak
  itself (or transient system UI) is focused;
- `lastSeenContext`: last external context, used for the “Last active” UI;
- `observedSourceID`: last actual TIS source seen by the controller;
- `pendingAppliedSourceID` / `pendingPreviousSourceID` / `pendingDeadline`:
  an automatic switch waiting for TIS confirmation;
- `guardSourceID` / `guardDeadline`: short settle window after a confirmed
  automatic switch;
- `activeRuleID`, `activeRuleOrigin`, `activeScope`: what is currently applied
  and why (for UI only; never persisted as history).

Tick algorithm:

1. If `currentSourceID` is missing → no-op.
2. If context is `nil` (Gilak or transient UI frontmost): clear pending /
   guard, set `activeContext = nil`, keep `lastSeenContext`, clear active rule
   metadata. Layout changes inside Gilak never leak into the previous app.
3. If context identity changed:
   - adopt new context, clear pending/guard;
   - if monitoring disabled → do nothing (no switch, no learn);
   - resolve a rule:
     - if its layout is not installed → emit `unavailable`, keep current layout;
     - if it equals current source → emit `restored` (`didSwitch = false`);
     - else call `applyLayout`; success sets pending and emits `restored`
       (`didSwitch = true`), failure emits `unavailable`;
   - if no rule → record current layout as learned, emit `learned`.
4. Same context with pending apply:
   - TIS reached target → clear pending, start guard window;
   - TIS reports a third layout → user changed during the in-flight switch;
     clear pending and record manual change;
   - still previous layout before deadline → keep waiting;
   - deadline passed → abandon pending, resync without recording.
5. Guard window (300 ms):
   - if an external override (for example macOS's own automatic input-source
     switching) changes the source away from the just-applied target, re-apply
     the target instead of recording it as a manual change;
   - when expired, fall through to normal detection.
6. Manual source change: record for the active context's primary scope, set
   active origin `.manual`, emit `userChanged`.
7. Paused: context tracking continues, but no apply/learn/record occurs.
   `reevaluate` on resume applies the saved rule or learns the current layout.

`reevaluate` is used when settings or a rule change: it clears pending/guard,
uses the current TIS source, and re-enters the active external context. Rule
edits call it directly; nothing is logged.

## 6. Coordinator and UI

`AppCoordinator` (MainActor `ObservableObject`) wires services, controller,
persistence, notifications, and UI state:

- polling `Task` every 0.2–2.0 s (default 0.4 s; clamped), plus immediate ticks
  on `NSWorkspace.didActivateApplicationNotification` and the TIS distributed
  notification;
- refreshes available layouts every 5 s;
- discards controller `MemoryEvent`s after updating visible active-context
  state; they are never stored or logged;
- handles Accessibility permission prompts/settings deep link, launch at login
  (`SMAppService.mainApp`), data folder reveal, and reset.

SwiftUI scenes:

- `Window("Gilak", id: "main")` with hidden title bar, default 1140×760,
  min content size 1060×700;
- `MenuBarExtra` (menu style) showing the currently selected layout's short
  code (e.g. `EN`, `GE`, `RU`) as plain text; the full layout name and context
  appear inside the menu. The menu has pause, permission action, navigation
  shortcuts, and quit.

Views:

- **Sidebar**: brand, Overview / Layout Rules / Settings, mini live status
  card with current layout and pause button.
- **Overview**: monitoring status + pause, permission banner when needed,
  active/last context card, three rule counters, “How it works”.
- **Layout Rules**: segmented Web / Windows / Apps scope with counts, search,
  rows with scope icon, context title/detail, updated time, layout menu to
  change the rule, trash button, per-scope explanatory footer, Forget All alert.
- **Settings**: Update check, memory toggles, permission status + polling speed, launch at
  login, menu-bar preview, rule count, data file path + Reveal, Reset All
  Memory alert.
- **Menu bar**: current layout + context line, status note, Pause Memory,
  Grant Access, Open Gilak / Layout Rules / Settings, Check for Updates, Quit.
  Gilak appears in the Dock while the main window is showing Settings.

Design: native materials (`regularMaterial` cards, sidebar `NSVisualEffectView`),
indigo/cyan accent, rounded typography, custom app icon generated by
`scripts/make_icon.swift`.

## 7. Edge cases and deliberate choices

- **Own app/ignored windows**: while Gilak or transient system UI is
  focused, memory is suspended. Chrome incognito/private windows are ignored
  via `PrivateWindowDetector` (window-title markers `(Incognito)`,
  `New Incognito Tab`, `(Private)`, `New InPrivate tab`, etc.); the provider
  returns `nil`, so layouts are neither switched nor learned there. No
  Automation/AppleScript permission is used.
- **Transient/system UI**: non-regular apps (login window, Dock, Control
  Center, permission prompts) produce `nil` context and suspend memory.
- **Chrome renderer processes**: renderer PIDs are irrelevant; the browser's
  frontmost window + active tab URL is the semantic context. Installed PWAs
  are separate regular app processes and are supported.
- **Window title changes**: do not trigger switches; identity uses window id.
- **Finder desktop**: no layer-0 window match → app-level fallback.
- **Multiple windows**: CGWindowID is selected by IoU of AX frame and CG
  bounds, then title match, then z-order; when AX cannot match any window, the
  provider falls back to app-level context rather than guessing another window.
- **Missing layout**: if a saved layout was removed/disabled in macOS, the
  rule is preserved, an `unavailable` event is logged, and the current layout
  is kept. The Rules UI marks it with a warning badge (`⚠️ !`).
- **Web apps without URL routing** (chat state never changes URL/path/fragment,
  e.g. some WhatsApp Web versions): not distinguishable via Accessibility
  alone; they fall back to window/app rules. A future browser-extension
  companion could add DOM-level keys if needed.
- **Full-screen / other Spaces**: polling detects when the focused window
  returns; minimized/background windows are not queried.
- **Sandbox**: the app is intentionally not sandboxed, because it must read
  other apps' Accessibility trees and change the global input source.

## 8. Testing strategy

`GilakCore` is UI- and system-free and covered by 63 XCTest cases:

- **WebContextParserTests (17)**: Telegram numeric/username/forum-topic keys,
  `/a` vs `/k`, non-chat pages, `www` stripping, trailing slashes, query
  dropping, fragment preservation/decoding, path normalization, truncation,
  invalid schemes, ports, root routes; Chrome New Tab, Chrome internal page
  routes, Edge/Brave/about:newtab, and accepted/rejected document schemes.
- **LayoutMemoryEngineTests (11)**: web > window > app precedence, feature
  toggles, write policy per scope, fallback preservation when disabled, name
  preservation, edit/delete, identity helpers, scope filtering.
- **LayoutMemoryControllerTests (21)**: Telegram chat A=ge / chat B=ru flow;
  Chrome ↔ installed Telegram Web PWA shared web rule with separate bundles;
  Chrome tabs remembered by URL including New Tab and same-title/different-URL
  tabs; Terminal/Finder per-window + app fallback; unseen chat precedence;
  pause and resume; Gilak self-suspension; pending switch timeout;
  third-layout during pending; late macOS override guard; apply failure;
  missing layout; app-level context; delete active rule; rule edits;
  title-only changes; unknown current source.
- **ModelAndPersistenceTests (14)**: layout codes/flags, fallbacks, context
  display helpers, Codable round-trips, settings defaults/partial JSON,
  settings store, legacy settings-key migration, state persistence round-trip,
  legacy KeyContext folder migration (and no-overwrite behavior), legacy
  activity/lastUsedAt cleanup, corrupt/missing file handling, private-window
  title detection.

Manual/live verification on this machine:

- `swift build` and `scripts/build_app.sh release` succeed (Xcode 27.3,
  Swift 6.4.4, arm64, macOS 27.3).
- Built app launches and creates its window without crashing.
- Carbon TIS script verified real switching:
  `US → Georgian-QWERTY → Russian-Phonetic → US` returns status `0`.
- **Stable-signed app installed at `/Applications/Gilak.app`**:
  `Apple Distribution: Shopinspector, LLC (PVC3SL49D2)`, Team `PVC3SL49D2`.
  Designated requirement is `identifier "com.alex.keycontext" and anchor apple
  generic and certificate leaf[subject.CN] = "Apple Distribution:
  Shopinspector, LLC (PVC3SL49D2)" …` — certificate-based, not CDHash-based.
  `codesign --verify --deep --strict` passes. System & App Protection
  Override access was granted once and survived subsequent rebuilds signed
  with the same identity (verified via `com.apple.accessibility.per-app-access`
  logs: `trusted result=1 access=global`).
- **Live Chrome 159 tab test** (temporary profile + DevTools protocol, no user
  profile changes): activating `chrome://newtab/`, `https://example.org/`,
  `https://example.com/`, and `https://example.net/` updated the AX document
  URL each time; `AccessibilityURLFinder` resolved `chrome://newtab/` and
  `https://example.org/` correctly on tab switches.
- **No logging/history**: source contains no `print`/`NSLog`/`os_log`/`Logger`
  calls; `state.json` contains only `schemaVersion` and `rules`. The app no
  longer records restores, pauses, layout changes, diagnostics, or last-used
  timestamps.
- **Incognito ignored**: a pure incognito Chrome window (`--incognito`,
  `https://example.com/`) in a temporary profile left `state.json` untouched
  (same size and mtime; no `example.com` rule). `PrivateWindowDetector` matched
  Chrome's `(Incognito)` window-title marker.
- **SwiftUI update churn**: `AppCoordinator` only publishes changed values on
  each tick, eliminating repeated “Publishing changes from within view updates”
  runtime faults.
- **Accessibility-dependent context extraction** requires the user to grant
  access in System Settings (Choose Apps on macOS 27.3+); it cannot be
  functional without that explicit consent.

## 9. Future improvements

1. `AXObserver` notifications for focused-window/focused-UI changes to reduce
   latency below the poll interval (polling remains the correctness fallback).
2. Optional browser extension/bridge for DOM-aware sub-contexts when URL does
   not carry chat identity (WhatsApp Web, some Electron chat apps).
3. Per-app ignore list and per-window pinned rules.
4. Stale window-rule cleanup UI (group rules for windows not seen this session).
5. Developer ID notarization for wider distribution, and certificate renewal.
   Local builds now use the stable `Apple Distribution: Shopinspector, LLC
   (PVC3SL49D2)` identity when present, giving a certificate-based designated
   requirement so a grant to `/Applications/Gilak.app` survives rebuilds
   signed with the same identity. That certificate expires March 12, 2027;
   after renewal/replacement the app must be re-added in the privacy pane.
   Ad-hoc builds remain tied to their CDHash and reset grants on every rebuild.
6. Optional layout HUD/notification when a layout is automatically switched.
