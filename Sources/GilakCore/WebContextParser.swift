import Foundation

/// Converts browser URLs into stable web-app sub-context identities.
///
/// Canonical form:
///   host (lowercased, without `www.`) + normalized path (no trailing slash)
///   + `#fragment` when present. Query parameters are intentionally dropped
///   because they often contain volatile tracking/session data.
///
/// Besides `http(s)`, browser-internal pages are supported as their own
/// contexts: `chrome://newtab/` (and the equivalent schemes of Chromium-based
/// browsers) and `about:newtab` / `about:home`. Other `chrome://` / `edge://`
/// pages (settings, extensions, history, …) are keyed by host + path so they
/// do not get mixed with ordinary websites. `about:blank`, `devtools://`,
/// `file://`, and similar transient/internal URLs are ignored.
public enum WebContextParser {
    public static let browserInternalSchemes: Set<String> = [
        "chrome", "chrome-search", "edge", "brave", "vivaldi", "opera", "arc"
    ]

    /// Whether a URL is acceptable as a document context.
    public static func accepts(url: URL) -> Bool {
        guard let scheme = url.scheme?.lowercased(), !scheme.isEmpty else { return false }
        if scheme == "http" || scheme == "https" {
            return !(url.host ?? "").isEmpty
        }
        if scheme == "about" {
            guard let page = aboutPageName(url) else { return false }
            return page == "newtab" || page == "home"
        }
        if browserInternalSchemes.contains(scheme) {
            if let host = url.host, !host.isEmpty { return true }
            // Some opaque internal URLs (e.g. chrome://newtab without host via
            // malformed input) are not accepted; real Chrome pages have host.
            return false
        }
        return false
    }

    public static func parse(_ url: URL) -> WebContext? {
        parse(url, preservingRawURL: true)
    }

    public static func parse(_ raw: String) -> WebContext? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed) else { return nil }
        return parse(url)
    }

    private static func parse(_ url: URL, preservingRawURL: Bool) -> WebContext? {
        guard let scheme = url.scheme?.lowercased() else { return nil }

        // Chromium internal pages: chrome://, edge://, brave://, …
        if browserInternalSchemes.contains(scheme) {
            guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
            guard var hostOnly = components.host?.lowercased(), !hostOnly.isEmpty else { return nil }
            while hostOnly.hasSuffix(".") { hostOnly.removeLast() }
            if hostOnly.hasPrefix("www.") { hostOnly.removeFirst(4) }
            guard !hostOnly.isEmpty else { return nil }

            let normalizedPath = normalizePath(components.percentEncodedPath)
            let rawFragment = components.percentEncodedFragment ?? ""
            let fragment = rawFragment.removingPercentEncoding ?? rawFragment
            let route = normalizedPath + (fragment.isEmpty ? "" : "#\(fragment)")
            let hostField = "\(scheme)://\(hostOnly)"
            let browser = browserName(for: scheme)
            let pageName = internalPageName(forHostField: hostField)

            let title: String
            if pageName == "New Tab" {
                title = "\(browser) · New Tab"
            } else if normalizedPath == "/", fragment.isEmpty {
                title = "\(browser) · \(pageName)"
            } else {
                title = "\(browser) · \(pageName) · \(route)"
            }

            return WebContext(
                rawURL: preservingRawURL ? url.absoluteString : "\(hostField)\(route)",
                host: hostField,
                route: route,
                displayTitle: title,
                kind: .browserInternal
            )
        }

        // Firefox-style about:newtab / about:home.
        if scheme == "about" {
            guard let page = aboutPageName(url), page == "newtab" || page == "home" else { return nil }
            let hostField = "about:\(page)"
            return WebContext(
                rawURL: preservingRawURL ? url.absoluteString : "\(hostField)/",
                host: hostField,
                route: "/",
                displayTitle: "Firefox · New Tab",
                kind: .browserInternal
            )
        }

        guard scheme == "http" || scheme == "https" else { return nil }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        guard var host = components.host?.lowercased(), !host.isEmpty else { return nil }

        if host.hasPrefix("www.") {
            host.removeFirst(4)
        }
        while host.hasSuffix(".") {
            host.removeLast()
        }
        guard !host.isEmpty else { return nil }

        let normalizedPath = normalizePath(components.percentEncodedPath)
        let rawFragment = components.percentEncodedFragment ?? ""
        let fragment = rawFragment.removingPercentEncoding ?? rawFragment
        let route = normalizedPath + (fragment.isEmpty ? "" : "#\(fragment)")

        if isTelegramHost(host) {
            let title: String
            if let chat = telegramChatLabel(fragment: fragment) {
                title = "Telegram · \(chat)"
            } else if normalizedPath == "/" {
                title = "Telegram Web"
            } else {
                title = "Telegram Web · \(normalizedPath)"
            }
            return WebContext(
                rawURL: preservingRawURL ? url.absoluteString : "\(scheme)://\(host)\(route)",
                host: host,
                route: route,
                displayTitle: title,
                kind: .telegram
            )
        }

        let displayRoute: String
        if normalizedPath == "/" {
            displayRoute = fragment.isEmpty ? "" : "#\(fragment)"
        } else {
            displayRoute = normalizedPath + (fragment.isEmpty ? "" : "#\(fragment)")
        }
        let truncatedRoute = displayRoute.count > 44 ? String(displayRoute.prefix(41)) + "…" : displayRoute
        let title = displayRoute.isEmpty ? host : "\(host) · \(truncatedRoute)"
        return WebContext(
            rawURL: preservingRawURL ? url.absoluteString : "\(scheme)://\(host)\(route)",
            host: host,
            route: route,
            displayTitle: title,
            kind: .generic
        )
    }

    public static func normalizePath(_ raw: String) -> String {
        var path = raw
        if path.isEmpty { path = "/" }
        while path.contains("//") {
            path = path.replacingOccurrences(of: "//", with: "/")
        }
        if !path.hasPrefix("/") { path = "/" + path }
        while path.count > 1 && path.hasSuffix("/") {
            path.removeLast()
        }
        return path.isEmpty ? "/" : path
    }

    public static func isTelegramHost(_ host: String) -> Bool {
        host == "web.telegram.org" || host == "telegram.org" || host.hasSuffix(".telegram.org")
    }

    /// Friendly page name for an internal host field such as
    /// `chrome://newtab` → “New Tab”, `chrome://settings` → “Settings”.
    public static func internalPageName(forHostField hostField: String) -> String {
        let lower = hostField.lowercased()
        if lower.hasSuffix("://newtab")
            || lower.hasSuffix("://local-ntp")
            || lower == "about:newtab"
            || lower == "about:home" {
            return "New Tab"
        }

        let afterScheme: String
        if let range = lower.range(of: "://") {
            afterScheme = String(lower[range.upperBound...])
        } else if let colon = lower.firstIndex(of: ":") {
            afterScheme = String(lower[lower.index(after: colon)...])
        } else {
            afterScheme = lower
        }
        let component = afterScheme.split(separator: "/").first.map(String.init) ?? afterScheme
        let words = component.replacingOccurrences(of: "-", with: " ").split(separator: " ")
        let named = words.map { word -> String in
            guard let first = word.first else { return "" }
            return String(first).uppercased() + word.dropFirst()
        }.joined(separator: " ")
        return named.isEmpty ? "Browser Page" : named
    }

    private static func browserName(for scheme: String) -> String {
        switch scheme {
        case "chrome", "chrome-search": return "Chrome"
        case "edge": return "Edge"
        case "brave": return "Brave"
        case "vivaldi": return "Vivaldi"
        case "opera": return "Opera"
        case "arc": return "Arc"
        default: return "Browser"
        }
    }

    private static func aboutPageName(_ url: URL) -> String? {
        let absolute = url.absoluteString
        guard absolute.lowercased().hasPrefix("about:") else { return nil }
        let rest = String(absolute.dropFirst("about:".count))
        let page = rest.split(whereSeparator: { $0 == "?" || $0 == "#" || $0 == "/" }).first.map(String.init) ?? ""
        return page.lowercased()
    }

    private static func telegramChatLabel(fragment: String) -> String? {
        guard !fragment.isEmpty else { return nil }
        if fragment.hasPrefix("@") {
            return "chat \(fragment)"
        }
        if fragment.hasPrefix("?") {
            // Telegram Web sometimes uses query-in-fragment links, e.g. #?tgaddr=...
            return nil
        }
        let base = fragment.split(separator: "_", maxSplits: 1).first.map(String.init) ?? fragment
        if isSignedInteger(base) {
            return "chat \(fragment)"
        }
        return nil
    }

    private static func isSignedInteger(_ value: String) -> Bool {
        guard !value.isEmpty else { return false }
        var index = value.startIndex
        if value[index] == "-" || value[index] == "+" {
            index = value.index(after: index)
            guard index < value.endIndex else { return false }
        }
        return value[index...].allSatisfy { $0.isNumber }
    }
}
