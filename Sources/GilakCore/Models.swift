import Foundation

// MARK: - Scope

/// The level at which a keyboard layout can be remembered.
public enum ContextScope: String, Codable, CaseIterable, Identifiable, Sendable {
    case web
    case window
    case app

    public var id: String { rawValue }

    public var shortTitle: String {
        switch self {
        case .web: return "Web"
        case .window: return "Window"
        case .app: return "App"
        }
    }

    public var pluralTitle: String {
        switch self {
        case .web: return "Web apps & chats"
        case .window: return "Open windows"
        case .app: return "App fallbacks"
        }
    }

    public var title: String {
        switch self {
        case .web: return "Web page / chat"
        case .window: return "Window"
        case .app: return "App fallback"
        }
    }

    public var systemImage: String {
        switch self {
        case .web: return "globe"
        case .window: return "macwindow"
        case .app: return "app.badge"
        }
    }
}

// MARK: - Input sources

/// A selectable keyboard input source, described independently from Carbon.
public struct InputSource: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let languages: [String]
    public let shortCode: String
    public let flag: String

    public init(id: String, name: String, languages: [String]) {
        self.id = id
        self.name = name
        self.languages = languages
        let presentation = LayoutPresentation.describe(id: id, languages: languages)
        self.shortCode = presentation.shortCode
        self.flag = presentation.flag
    }
}

/// Lightweight, UI-friendly naming for macOS input sources.
public enum LayoutPresentation {
    private static let knownFragments: [(needle: String, code: String, flag: String)] = [
        ("georgian", "GE", "🇬🇪"),
        ("russian", "RU", "🇷🇺"),
        ("ukrainian", "UA", "🇺🇦"),
        ("armenian", "HY", "🇦🇲"),
        ("azerbaijani", "AZ", "🇦🇿"),
        ("kazakh", "KK", "🇰🇿"),
        ("hebrew", "HE", "🇮🇱"),
        ("arabic", "AR", "🇸🇦"),
        ("persian", "FA", "🇮🇷"),
        ("turkish", "TR", "🇹🇷"),
        ("greek", "EL", "🇬🇷"),
        ("german", "DE", "🇩🇪"),
        ("french", "FR", "🇫🇷"),
        ("spanish", "ES", "🇪🇸"),
        ("italian", "IT", "🇮🇹"),
        ("portuguese", "PT", "🇵🇹"),
        ("dutch", "NL", "🇳🇱"),
        ("swedish", "SV", "🇸🇪"),
        ("norwegian", "NO", "🇳🇴"),
        ("danish", "DA", "🇩🇰"),
        ("finnish", "FI", "🇫🇮"),
        ("polish", "PL", "🇵🇱"),
        ("czech", "CS", "🇨🇿"),
        ("slovak", "SK", "🇸🇰"),
        ("hungarian", "HU", "🇭🇺"),
        ("romanian", "RO", "🇷🇴"),
        ("bulgarian", "BG", "🇧🇬"),
        ("serbian", "SR", "🇷🇸"),
        ("croatian", "HR", "🇭🇷"),
        ("slovenian", "SL", "🇸🇮"),
        ("estonian", "ET", "🇪🇪"),
        ("latvian", "LV", "🇱🇻"),
        ("lithuanian", "LT", "🇱🇹"),
        ("icelandic", "IS", "🇮🇸"),
        ("irish", "GA", "🇮🇪"),
        ("welsh", "CY", "🏴󠁧󠁢󠁷󠁬󠁳󠁿"),
        ("pinyin", "ZH", "🇨🇳"),
        ("scim", "ZH", "🇨🇳"),
        ("japanese", "JA", "🇯🇵"),
        ("kotoeri", "JA", "🇯🇵"),
        ("romaji", "JA", "🇯🇵"),
        ("korean", "KO", "🇰🇷"),
        ("thai", "TH", "🇹🇭"),
        ("vietnamese", "VI", "🇻🇳"),
        ("hindi", "HI", "🇮🇳"),
        ("british", "EN", "🇬🇧"),
        ("australian", "EN", "🇦🇺"),
        ("canadian", "EN", "🇨🇦"),
        ("newzealand", "EN", "🇳🇿"),
        ("irish", "EN", "🇮🇪")
    ]

    private static let languageFallback: [String: (String, String)] = [
        "en": ("EN", "🇺🇸"),
        "ru": ("RU", "🇷🇺"),
        "ka": ("GE", "🇬🇪"),
        "uk": ("UA", "🇺🇦"),
        "hy": ("HY", "🇦🇲"),
        "az": ("AZ", "🇦🇿"),
        "kk": ("KK", "🇰🇿"),
        "de": ("DE", "🇩🇪"),
        "fr": ("FR", "🇫🇷"),
        "es": ("ES", "🇪🇸"),
        "it": ("IT", "🇮🇹"),
        "pt": ("PT", "🇵🇹"),
        "nl": ("NL", "🇳🇱"),
        "sv": ("SV", "🇸🇪"),
        "no": ("NO", "🇳🇴"),
        "nb": ("NO", "🇳🇴"),
        "da": ("DA", "🇩🇰"),
        "fi": ("FI", "🇫🇮"),
        "pl": ("PL", "🇵🇱"),
        "cs": ("CS", "🇨🇿"),
        "sk": ("SK", "🇸🇰"),
        "hu": ("HU", "🇭🇺"),
        "ro": ("RO", "🇷🇴"),
        "bg": ("BG", "🇧🇬"),
        "sr": ("SR", "🇷🇸"),
        "hr": ("HR", "🇭🇷"),
        "sl": ("SL", "🇸🇮"),
        "et": ("ET", "🇪🇪"),
        "lv": ("LV", "🇱🇻"),
        "lt": ("LT", "🇱🇹"),
        "is": ("IS", "🇮🇸"),
        "ga": ("GA", "🇮🇪"),
        "he": ("HE", "🇮🇱"),
        "ar": ("AR", "🇸🇦"),
        "fa": ("FA", "🇮🇷"),
        "tr": ("TR", "🇹🇷"),
        "el": ("EL", "🇬🇷"),
        "zh": ("ZH", "🇨🇳"),
        "ja": ("JA", "🇯🇵"),
        "ko": ("KO", "🇰🇷"),
        "th": ("TH", "🇹🇭"),
        "vi": ("VI", "🇻🇳"),
        "hi": ("HI", "🇮🇳")
    ]

    public static func describe(id: String, languages: [String]) -> (shortCode: String, flag: String) {
        let lower = id.lowercased()

        // US English variants are checked before the generic English fragments.
        if lower.hasSuffix(".us") || lower.hasSuffix(".abc") || lower.hasSuffix(".usinternational") || lower.hasSuffix(".usinternational-pc") {
            return ("EN", "🇺🇸")
        }
        if lower.hasSuffix(".british") || lower.hasSuffix(".british-pc") {
            return ("EN", "🇬🇧")
        }
        if lower.hasSuffix(".australian") {
            return ("EN", "🇦🇺")
        }
        if lower.hasSuffix(".canadian") || lower.hasSuffix(".canadian-csa") {
            return ("EN", "🇨🇦")
        }

        for entry in knownFragments where lower.contains(entry.needle) {
            // The generic "irish" fragment is used both for the Irish language
            // and for the Irish English layout. Prefer the layout name suffix.
            if entry.needle == "irish", !lower.hasSuffix(".irish") {
                continue
            }
            return (entry.code, entry.flag)
        }

        for language in languages {
            let base = language.lowercased()
                .split(whereSeparator: { $0 == "_" || $0 == "-" })
                .first
                .map(String.init) ?? language.lowercased()
            if let found = languageFallback[base] {
                return found
            }
        }

        let suffix = lower.split(separator: ".").last.map(String.init) ?? lower
        let letters = suffix.uppercased().prefix(2)
        return (letters.isEmpty ? "KL" : String(letters), "🌐")
    }
}

// MARK: - Web context

public enum WebAppKind: String, Codable, Sendable {
    case telegram
    case browserInternal
    case generic
}

/// A normalized web app sub-context, such as a Telegram chat or a routed page.
public struct WebContext: Equatable, Codable, Hashable, Sendable {
    public let rawURL: String
    public let host: String
    /// Normalized path plus fragment, without query. Example: `/a#-1001234567890`.
    public let route: String
    public let displayTitle: String
    public let kind: WebAppKind

    public init(rawURL: String, host: String, route: String, displayTitle: String, kind: WebAppKind) {
        self.rawURL = rawURL
        self.host = host
        self.route = route
        self.displayTitle = displayTitle
        self.kind = kind
    }

    /// Web rules are shared across browsers and PWAs.
    public var ruleID: String { "web|\(host)|\(route)" }

    public var compactName: String {
        switch kind {
        case .telegram: return "Telegram"
        case .browserInternal: return internalShortName
        case .generic: return host
        }
    }

    /// Human-friendly name for browser pages such as `chrome://newtab` or
    /// `chrome://settings`.
    public var internalShortName: String {
        WebContextParser.internalPageName(forHostField: host)
    }

    public var isTelegramChat: Bool {
        guard kind == .telegram else { return false }
        guard let hash = route.firstIndex(of: "#") else { return false }
        let fragment = String(route[route.index(after: hash)...])
        guard !fragment.isEmpty else { return false }
        if fragment.hasPrefix("@") { return true }
        let base = fragment.split(separator: "_", maxSplits: 1).first.map(String.init) ?? fragment
        var index = base.startIndex
        if base[index] == "-" || base[index] == "+" {
            index = base.index(after: index)
            guard index < base.endIndex else { return false }
        }
        return base[index...].allSatisfy { $0.isNumber }
    }

    public var canonicalURL: String { "\(host)\(route)" }
}

// MARK: - Focus context

/// A snapshot of the focused window or web app context.
public struct FocusContext: Equatable, Codable, Sendable {
    public var bundleIdentifier: String
    public var appName: String
    public var pid: Int32
    public var windowNumber: UInt32?
    public var windowTitle: String?
    public var web: WebContext?
    public var capturedAt: Date

    public init(
        bundleIdentifier: String,
        appName: String,
        pid: Int32,
        windowNumber: UInt32? = nil,
        windowTitle: String? = nil,
        web: WebContext? = nil,
        capturedAt: Date = Date()
    ) {
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.pid = pid
        self.windowNumber = windowNumber
        self.windowTitle = windowTitle
        self.web = web
        self.capturedAt = capturedAt
    }

    public var webRuleID: String? { web?.ruleID }

    public var windowRuleID: String? {
        guard let windowNumber else { return nil }
        return "window|\(bundleIdentifier)|\(windowNumber)"
    }

    public var appRuleID: String { "app|\(bundleIdentifier)" }

    public var primaryScope: ContextScope {
        if web != nil { return .web }
        if windowNumber != nil { return .window }
        return .app
    }

    public var primaryRuleID: String {
        web?.ruleID ?? windowRuleID ?? appRuleID
    }

    /// Identity used to detect context switches. Window title is intentionally
    /// excluded because apps update titles frequently (songs, terminal prompts).
    public var identityKey: String {
        let windowPart = windowNumber.map(String.init) ?? "app"
        let webPart = web?.ruleID ?? "none"
        return "\(bundleIdentifier)|\(windowPart)|\(webPart)"
    }

    public var displayName: String {
        if let web { return web.displayTitle }
        if let title = windowTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
            return title
        }
        return appName
    }

    public var detailLine: String {
        if let web {
            return "\(appName) · \(web.rawURL)"
        }
        if let windowNumber {
            return "\(appName) · Window #\(windowNumber)"
        }
        return appName
    }

    public var compactName: String {
        if let web { return web.compactName }
        return appName
    }

    public var scopeDescription: String {
        if let web, web.isTelegramChat { return "Web chat" }
        switch primaryScope {
        case .web: return "Web page"
        case .window: return "Window"
        case .app: return "App"
        }
    }
}

// MARK: - Rules

public enum RuleOrigin: String, Codable, Sendable {
    case web
    case window
    case appFallback
    case learned
    case manual
    case none
}

public struct StoredRule: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var scope: ContextScope
    public var layoutID: String
    public var layoutName: String?
    public var displayName: String
    public var detail: String
    public var bundleIdentifier: String?
    public var appName: String?
    public var windowNumber: UInt32?
    public var windowTitle: String?
    public var host: String?
    public var route: String?
    public var url: String?
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: String,
        scope: ContextScope,
        layoutID: String,
        layoutName: String? = nil,
        displayName: String,
        detail: String,
        bundleIdentifier: String? = nil,
        appName: String? = nil,
        windowNumber: UInt32? = nil,
        windowTitle: String? = nil,
        host: String? = nil,
        route: String? = nil,
        url: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.scope = scope
        self.layoutID = layoutID
        self.layoutName = layoutName
        self.displayName = displayName
        self.detail = detail
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.windowNumber = windowNumber
        self.windowTitle = windowTitle
        self.host = host
        self.route = route
        self.url = url
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

// MARK: - Privacy windows

/// Chrome appends " (Incognito)" to incognito window titles; new incognito
/// tabs use "New Incognito Tab - Google Chrome". Similar markers cover other
/// browsers' private windows. Matching these exact markers avoids confusing an
/// ordinary page whose title merely contains the word "incognito".
public enum PrivateWindowDetector {
    private static let markers: [String] = [
        "(incognito)",
        "new incognito tab",
        "(private)",
        "new private tab",
        "(inprivate)",
        "new inprivate tab"
    ]

    public static func isPrivateWindowTitle(_ title: String?) -> Bool {
        guard let title else { return false }
        let lower = title.lowercased()
        return markers.contains(where: { lower.contains($0) })
    }
}

// MARK: - Settings

public struct AppSettings: Codable, Equatable, Sendable {
    /// Master switch for applying and learning layouts.
    public var isEnabled: Bool
    /// Remember layouts for normalized web app URLs (for example each Telegram chat).
    public var rememberWebContexts: Bool
    /// Remember layouts for individual open windows.
    public var rememberPerWindow: Bool
    /// Apply the per-app fallback when a window has no rule of its own.
    public var applyAppFallback: Bool
    /// Poll interval for the focused context, in seconds.
    public var pollInterval: Double

    public init(
        isEnabled: Bool = true,
        rememberWebContexts: Bool = true,
        rememberPerWindow: Bool = true,
        applyAppFallback: Bool = true,
        pollInterval: Double = 0.4
    ) {
        self.isEnabled = isEnabled
        self.rememberWebContexts = rememberWebContexts
        self.rememberPerWindow = rememberPerWindow
        self.applyAppFallback = applyAppFallback
        self.pollInterval = pollInterval
    }

    private enum CodingKeys: String, CodingKey {
        case isEnabled, rememberWebContexts, rememberPerWindow, applyAppFallback, pollInterval
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings()
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? defaults.isEnabled
        self.rememberWebContexts = try container.decodeIfPresent(Bool.self, forKey: .rememberWebContexts) ?? defaults.rememberWebContexts
        self.rememberPerWindow = try container.decodeIfPresent(Bool.self, forKey: .rememberPerWindow) ?? defaults.rememberPerWindow
        self.applyAppFallback = try container.decodeIfPresent(Bool.self, forKey: .applyAppFallback) ?? defaults.applyAppFallback
        self.pollInterval = try container.decodeIfPresent(Double.self, forKey: .pollInterval) ?? defaults.pollInterval
    }

    public var clampedPollInterval: Double {
        min(max(pollInterval, 0.2), 2.0)
    }
}

// MARK: - Persistence

public struct PersistedState: Codable, Equatable, Sendable {
    public var schemaVersion: Int
    public var rules: [String: StoredRule]

    public init(schemaVersion: Int = 2, rules: [String: StoredRule] = [:]) {
        self.schemaVersion = schemaVersion
        self.rules = rules
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, rules
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 2
        self.rules = try container.decodeIfPresent([String: StoredRule].self, forKey: .rules) ?? [:]
    }
}

public struct StatePersistence {
    public let fileURL: URL

    public init(fileURL: URL) {
        self.fileURL = fileURL
    }

    public init(directory: URL) {
        self.fileURL = directory.appendingPathComponent("state.json", isDirectory: false)
    }

    public static var `default`: StatePersistence {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return makeDefault(baseDirectory: base, fileManager: fm)
    }

    /// Builds the default persistence location under `base`, migrating a
    /// legacy `KeyContext/state.json` when `Gilak/state.json` does not exist yet.
    static func makeDefault(baseDirectory base: URL, fileManager: FileManager = .default) -> StatePersistence {
        let directory = base.appendingPathComponent("Gilak", isDirectory: true)
        let legacyDirectory = base.appendingPathComponent("KeyContext", isDirectory: true)
        let legacyFile = legacyDirectory.appendingPathComponent("state.json", isDirectory: false)
        let newFile = directory.appendingPathComponent("state.json", isDirectory: false)

        if fileManager.fileExists(atPath: legacyFile.path), !fileManager.fileExists(atPath: newFile.path) {
            do {
                try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
                try fileManager.moveItem(at: legacyFile, to: newFile)
                if let remaining = try? fileManager.contentsOfDirectory(atPath: legacyDirectory.path), remaining.isEmpty {
                    try? fileManager.removeItem(at: legacyDirectory)
                }
            } catch {
                // Leave legacy data untouched if migration fails.
            }
        }
        return StatePersistence(directory: directory)
    }

    public func load() -> PersistedState {
        guard let data = try? Data(contentsOf: fileURL) else {
            return PersistedState()
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let state = try? decoder.decode(PersistedState.self, from: data) else {
            return PersistedState()
        }
        return state
    }

    public func save(_ state: PersistedState) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(state)
        try data.write(to: fileURL, options: .atomic)
    }
}

public enum SettingsStore {
    public static let defaultKey = "gilak.settings.v1"
    public static let legacyKey = "keycontext.settings.v1"

    public static func load(from defaults: UserDefaults = .standard, key: String = defaultKey) -> AppSettings {
        if let data = defaults.data(forKey: key),
           let settings = try? JSONDecoder().decode(AppSettings.self, from: data) {
            return settings
        }
        // One-time migration from the previous app name.
        if key == defaultKey,
           let legacyData = defaults.data(forKey: legacyKey),
           let settings = try? JSONDecoder().decode(AppSettings.self, from: legacyData) {
            save(settings, to: defaults, key: defaultKey)
            defaults.removeObject(forKey: legacyKey)
            return settings
        }
        return AppSettings()
    }

    public static func save(_ settings: AppSettings, to defaults: UserDefaults = .standard, key: String = defaultKey) {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: key)
    }
}
