import Foundation

/// OS-version-aware copy for the Accessibility / System & App Protection Override
/// permission. macOS 27.3 replaced the one-switch Accessibility grant for
/// non-assistive apps with a scoped flow (Choose Apps) or a broad override.
enum PermissionGuidance {
    private static let version = ProcessInfo.processInfo.operatingSystemVersion

    /// macOS 27.3+ uses System & App Protection Override with Choose Apps / Override System Protections.
    static let usesScopedOverrideFlow: Bool = {
        version.majorVersion > 27 || (version.majorVersion == 27 && version.minorVersion >= 3)
    }()

    /// macOS 27.0–27.2 called the permission Device Control and Data Access.
    static let usesDeviceControlNaming: Bool = {
        !usesScopedOverrideFlow
            && (version.majorVersion > 27 || (version.majorVersion == 27 && version.minorVersion >= 0))
    }()

    static var paneName: String {
        if usesScopedOverrideFlow { return "System & App Protection Override" }
        if usesDeviceControlNaming { return "Device Control and Data Access" }
        return "Accessibility"
    }

    static var settingsPath: String {
        "System Settings › Privacy & Security › \(paneName)"
    }

    // MARK: Dashboard banner

    static var bannerTitle: String {
        if usesScopedOverrideFlow {
            return "Set up window & chat memory — choose apps, not full access"
        }
        if usesDeviceControlNaming {
            return "Grant Device Control and Data Access for full memory"
        }
        return "Grant Accessibility access for full memory"
    }

    static var bannerBody: String {
        if usesScopedOverrideFlow {
            return "macOS 27.3+ calls this System & App Protection Override. Click Set Up Access, then in System Settings click +, choose Gilak, click Choose Apps, and add only the apps you want separate rules for — e.g. Chrome, Telegram Web, Terminal, Finder."
        }
        if usesDeviceControlNaming {
            return "Per-window rules and web chat detection use Device Control and Data Access. Gilak reads only the focused window title/bounds and browser document URL — never page contents, messages, files, photos, or keystrokes."
        }
        return "Per-window rules and web chat detection need macOS Accessibility. Gilak reads only the focused window title/bounds and browser document URL — never page contents, messages, files, photos, or keystrokes."
    }

    /// Only shown on macOS 27.3+, where the broad override produces Apple's scary warning sheet.
    static var bannerNote: String? {
        guard usesScopedOverrideFlow else { return nil }
        return "Avoid “Override System Protections”: it triggers Apple’s broad “all your data” warning. With Choose Apps, apps you don’t add simply keep app-level memory."
    }

    static var primaryButtonTitle: String {
        usesScopedOverrideFlow ? "Set Up Access" : "Grant Access"
    }

    static var menuActionTitle: String {
        if usesScopedOverrideFlow { return "Set Up Window & Web Access…" }
        if usesDeviceControlNaming { return "Grant Device Control & Data Access…" }
        return "Grant Accessibility Access…"
    }

    // MARK: Settings

    static var settingsRowTitle: String {
        if usesScopedOverrideFlow { return "Window & web access" }
        if usesDeviceControlNaming { return "Device Control and Data Access" }
        return "Accessibility access"
    }

    static var settingsGrantedDetail: String {
        if usesScopedOverrideFlow {
            return "Granted — selected apps use per-window and per-chat rules; unselected apps stay at app-level memory."
        }
        return "Granted — per-window and web chat detection is active."
    }

    static var settingsDeniedDetail: String {
        if usesScopedOverrideFlow {
            return "Not granted — limited to app-level memory. Add Gilak in System & App Protection Override and choose Choose Apps."
        }
        return "Not granted — Gilak is limited to app-level memory."
    }

    static var setupSteps: [String] {
        if usesScopedOverrideFlow {
            return [
                "Open System Settings › Privacy & Security › System & App Protection Override (Set Up Access opens it and registers Gilak under Recently Requested).",
                "Click + and choose Gilak.",
                "Click Choose Apps — not Override System Protections. Select only the apps you want separate rules for, e.g. Google Chrome, Telegram Web, Terminal, Finder, and set each to At Any Time (or Ask First).",
                "Click Done. Apps you don’t add simply keep app-level memory; no file, message, or photo access is needed."
            ]
        }
        return [
            "Open System Settings › Privacy & Security › \(paneName).",
            "Turn on Gilak."
        ]
    }

    static var privacyNote: String {
        if usesScopedOverrideFlow {
            return "What Gilak actually reads: only the frontmost app, focused window bounds/title/id, and the browser document URL. It has no code to read files, Messages, Mail, browser content, photos, or keystrokes, and makes no network requests. macOS labels this API “Read, Change, Delete, and Export All Your Data” because System & App Protection Override is a broad system switch — not because Gilak asks for those apps. Use Choose Apps to limit it."
        }
        return "Gilak never records keystrokes, reads page text, or runs JavaScript. It reads only the frontmost app, focused window bounds/title/id, and the document URL exposed by macOS Accessibility."
    }

    static var appLevelContextHint: String {
        if usesScopedOverrideFlow {
            return "App-level memory. Add this app to Gilak’s Choose Apps list in System & App Protection Override to separate its windows and web chats."
        }
        return "App-level memory. Grant \(paneName) access to separate windows and web chats."
    }
}
