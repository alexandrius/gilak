import ApplicationServices
import Foundation
import GilakCore

/// Extracts the main document URL from browser and web-app windows using the
/// Accessibility tree. It never executes JavaScript or touches browser profiles.
final class AccessibilityURLFinder {
    private struct WebCandidate {
        let url: URL
        let area: CGFloat
    }

    private struct TreeScan {
        var addressURL: URL?
        var webCandidates: [WebCandidate] = []
    }

    private static let browserBundlePrefixes: [String] = [
        "com.google.chrome",
        "org.chromium.chromium",
        "com.apple.safari",
        "org.mozilla.firefox",
        "org.mozilla.firefoxdeveloperedition",
        "org.mozilla.nightly",
        "org.mozilla.librewolf",
        "com.microsoft.edgemac",
        "com.brave.browser",
        "company.thebrowser.browser",
        "com.vivaldi.vivaldi",
        "com.operasoftware.opera",
        "com.kagi.kagimacos",
        "com.pushplaylabs.sidekick",
        "ai.perplexity.comet",
        "com.duckduckgo.macos.browser",
        "com.sigmaos.sigmaos.macos"
    ]

    private static let electronBundleIDs: Set<String> = [
        "com.tinyspeck.slackmacgap",
        "com.hnc.discord",
        "com.microsoft.vscode",
        "notion.id",
        "md.obsidian",
        "com.github.githubclient",
        "com.microsoft.teams2",
        "com.microsoft.teams",
        "org.whispersystems.signal-desktop",
        "com.signaldesktop.signal",
        "com.whatsapp.desktop",
        "com.figma.desktop",
        "com.linear",
        "com.spotify.client"
    ]

    private static let webNameTokens: [String] = [
        "chrome", "chromium", "safari", "firefox", "edge", "brave", "vivaldi",
        "opera", "telegram", "slack", "discord", "notion", "electron",
        "whatsapp", "signal", "teams", "figma", "linear", "element", "sidekick",
        "comet", "zen browser", "dia"
    ]

    private var preparedPIDs = Set<pid_t>()

    static func isWebCapable(bundleIdentifier: String, appName: String) -> Bool {
        let bundle = bundleIdentifier.lowercased()
        if browserBundlePrefixes.contains(where: { bundle.hasPrefix($0) }) {
            return true
        }
        if electronBundleIDs.contains(bundle) {
            return true
        }
        let name = appName.lowercased()
        if name == "arc" || bundle.contains("thebrowser") {
            return true
        }
        return webNameTokens.contains(where: { name.contains($0) || bundle.contains($0) })
    }

    /// Chromium and Electron build their accessibility tree on demand. Setting
    /// these attributes makes web areas and AXURL visible to AX clients.
    func prepare(appElement: AXUIElement, pid: pid_t, bundleIdentifier: String) {
        guard !preparedPIDs.contains(pid) else { return }
        guard !bundleIdentifier.hasPrefix("com.apple.") else {
            preparedPIDs.insert(pid)
            return
        }
        let enhanced = AXUIElementSetAttributeValue(appElement, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
        let manual = AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        if enhanced == .success || manual == .success {
            preparedPIDs.insert(pid)
        }
    }

    func prunePreparedPIDs(keeping activePIDs: Set<pid_t>) {
        preparedPIDs.formIntersection(activePIDs)
    }

    func findURL(
        window: AXUIElement,
        focusedElement: AXUIElement?,
        bundleIdentifier: String,
        appName: String
    ) -> URL? {
        let focusedURL = focusedElement.flatMap { urlFromFocusedAncestors($0) }
        let documentURL = httpURL(fromAttribute: "AXDocument", of: window)
            ?? httpURL(fromAttribute: "AXURL", of: window)

        let scan: TreeScan
        if Self.isWebCapable(bundleIdentifier: bundleIdentifier, appName: appName) {
            scan = scanTree(window: window)
        } else {
            scan = TreeScan()
        }

        // Priority: the loaded document URL exposed by AXURL/AXDocument, then
        // the largest web-content container. Address-bar text is only a last
        // resort because it may be mid-edit or autocomplete text.
        var best: URL? = focusedURL ?? documentURL
        if best == nil, let largest = scan.webCandidates.max(by: { $0.area < $1.area }) {
            best = largest.url
        }
        if best == nil {
            best = scan.addressURL
        }

        // If the chosen URL dropped a hash route, prefer a web-content URL
        // with the same host and path that still carries the fragment
        // (Telegram, Gmail, ...).
        if let current = best,
           (current.fragment ?? "").isEmpty,
           let enriched = scan.webCandidates.first(where: {
               sameHostAndPath($0.url, current) && !($0.url.fragment ?? "").isEmpty
           }) {
            best = enriched.url
        }

        return best
    }

    // MARK: - Focused web area

    /// Walks from the focused element to the root and returns the outermost
    /// http(s) AXURL. Chromium exposes the document URL on a top-level
    /// AXGroup or AXWebArea, while Safari uses AXWebArea; reading AXURL on
    /// every ancestor covers both. The outermost URL wins so a focused link's
    /// target URL cannot shadow the document URL.
    private func urlFromFocusedAncestors(_ element: AXUIElement) -> URL? {
        var current: AXUIElement? = element
        var outermostWebURL: URL?
        var steps = 0

        while let node = current, steps < 20 {
            if let url = httpURL(fromAttribute: "AXURL", of: node) {
                outermostWebURL = url
            }
            current = axElement(node, "AXParent")
            steps += 1
        }
        return outermostWebURL
    }

    // MARK: - Browser chrome scan

    private func scanTree(window: AXUIElement) -> TreeScan {
        var scan = TreeScan()
        var queue: [(element: AXUIElement, depth: Int)] = [(window, 0)]
        var index = 0
        var visited = 0
        let maxNodes = 220
        let maxDepth = 12

        while index < queue.count, visited < maxNodes {
            let (element, depth) = queue[index]
            index += 1
            visited += 1

            let role = axString(element, "AXRole") ?? ""

            // Chromium exposes the active document URL on a top-level
            // AXGroup or AXWebArea (AXURL). WebKit uses AXWebArea. The first
            // URL-bearing content container is the active document, so record
            // it and do not descend into page content.
            if role == "AXWebArea" || role == "AXGroup" {
                if let url = httpURL(fromAttribute: "AXURL", of: element) {
                    let size = axFrame(element)?.size ?? .zero
                    let area = max(0, size.width) * max(0, size.height)
                    scan.webCandidates.append(WebCandidate(url: url, area: area))
                    if role == "AXWebArea" || area > 40_000 {
                        continue
                    }
                }
                if role == "AXWebArea" {
                    continue
                }
            }

            if scan.addressURL == nil, role == "AXTextField" || role == "AXComboBox" || role == "AXSearchField" {
                if let value = axString(element, "AXValue"), let url = parseBrowserFieldURL(value) {
                    scan.addressURL = url
                }
            }

            guard depth < maxDepth else { continue }
            let children = axChildren(element)
            for child in children.prefix(60) {
                queue.append((child, depth + 1))
            }
        }
        return scan
    }

    // MARK: - URL normalization helpers

    private func httpURL(fromAttribute attribute: String, of element: AXUIElement) -> URL? {
        guard let value = axCopyAttribute(element, attribute) else { return nil }
        if let url = value as? URL {
            return isSupportedDocumentURL(url) ? url : nil
        }
        if let nsURL = value as? NSURL {
            let url = nsURL as URL
            return isSupportedDocumentURL(url) ? url : nil
        }
        if let string = value as? String {
            return parseBrowserFieldURL(string)
        }
        return nil
    }

    private func parseBrowserFieldURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !trimmed.contains(where: { $0.isWhitespace }) else { return nil }

        if let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), !scheme.isEmpty {
            if scheme == "http" || scheme == "https" || scheme == "about"
                || WebContextParser.browserInternalSchemes.contains(scheme) {
                return isSupportedDocumentURL(url) ? url : nil
            }
            if scheme != "localhost" {
                return nil
            }
        }

        // Omnibox values often omit the scheme, e.g. "web.telegram.org/a/#123".
        if !trimmed.contains("://") {
            let candidate: String
            if trimmed.hasPrefix("localhost") {
                candidate = "http://" + trimmed
            } else if trimmed.contains(".") {
                candidate = "https://" + trimmed
            } else {
                return nil
            }
            if let url = URL(string: candidate), isSupportedDocumentURL(url) {
                return url
            }
        }
        return nil
    }

    /// Supported document URLs include ordinary http(s) pages and
    /// browser-internal pages such as chrome://newtab/ or about:newtab.
    private func isSupportedDocumentURL(_ url: URL) -> Bool {
        WebContextParser.accepts(url: url)
    }

    private func canonicalHost(_ url: URL) -> String {
        var host = (url.host ?? "").lowercased()
        if host.hasPrefix("www.") { host.removeFirst(4) }
        return host
    }

    private func sameHost(_ lhs: URL, _ rhs: URL) -> Bool {
        canonicalHost(lhs) == canonicalHost(rhs)
    }

    private func sameHostAndPath(_ lhs: URL, _ rhs: URL) -> Bool {
        guard sameHost(lhs, rhs) else { return false }
        let lhsPath = (lhs.path.isEmpty ? "/" : lhs.path).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let rhsPath = (rhs.path.isEmpty ? "/" : rhs.path).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return lhsPath == rhsPath
    }
}
