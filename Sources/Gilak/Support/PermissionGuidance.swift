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
        "Set up window and chat memory"
    }

    static var bannerBody: String {
        "Set Up Access opens \(paneName) and a helper with a draggable Gilak icon. App-level memory is already available."
    }

    /// Only shown on macOS 27.3+, where the broad override produces Apple's scary warning sheet.
    static var bannerNote: String? {
        guard usesScopedOverrideFlow else { return nil }
        return "Select Choose Apps to grant access only to the browser or apps you want Gilak to distinguish."
    }

    static var primaryButtonTitle: String {
        "Set Up Access"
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
        [
            "Click Set Up Access to open \(settingsPath).",
            "Drag Gilak.app from the helper into the app list, or click + and choose Gilak.app.",
            permissionConfirmation
        ]
    }

    static var permissionConfirmation: String {
        if usesScopedOverrideFlow {
            return "Select Choose Apps, pick the apps you want Gilak to distinguish, and click Done."
        }
        return "Turn on Gilak in the list and confirm the change if macOS asks."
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
