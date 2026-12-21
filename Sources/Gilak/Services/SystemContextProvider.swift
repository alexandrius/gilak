import AppKit
import ApplicationServices
import Foundation
import GilakCore

/// Immutable description of the frontmost app captured on the main thread.
/// Accessibility tree queries then run on a background queue with this snapshot.
struct FrontmostAppSnapshot: Sendable {
    let pid: pid_t
    let bundleIdentifier: String
    let appName: String
    let capturedAt: Date
}

/// Builds the focused-context snapshot from NSWorkspace + the Accessibility API.
///
/// Without Accessibility permission the provider degrades gracefully to
/// app-level contexts, so per-app memory still works.
/// Thread-safety: `frontmostSnapshot()` only reads NSWorkspace on the main
/// thread, and all Accessibility state (`urlFinder`) is touched exclusively
/// on the coordinator's serial context queue. Hence `@unchecked Sendable`.
final class SystemContextProvider: @unchecked Sendable {
    private let urlFinder = AccessibilityURLFinder()

    private struct WindowMatch {
        let number: UInt32
        let title: String?
    }

    /// Called on the main thread. Returns `nil` for Gilak itself and for
    /// non-regular apps (login window, Dock, Control Center, system prompts).
    func frontmostSnapshot() -> FrontmostAppSnapshot? {
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        let pid = app.processIdentifier
        guard pid != getpid() else { return nil }
        guard app.activationPolicy == .regular else { return nil }

        let bundleIdentifier = app.bundleIdentifier ?? "pid.\(pid)"
        let appName = app.localizedName ?? bundleIdentifier
        return FrontmostAppSnapshot(
            pid: pid,
            bundleIdentifier: bundleIdentifier,
            appName: appName,
            capturedAt: Date()
        )
    }

    /// Runs on a dedicated background queue. All AX calls use bounded timeouts.
    /// Returns `nil` for ignored windows such as Chrome Incognito windows; the
    /// controller then leaves the current layout alone and records nothing.
    func context(for snapshot: FrontmostAppSnapshot) -> FocusContext? {
        let pid = snapshot.pid
        let bundleIdentifier = snapshot.bundleIdentifier
        let appName = snapshot.appName
        let now = Date()

        let appOnly = FocusContext(
            bundleIdentifier: bundleIdentifier,
            appName: appName,
            pid: pid,
            windowNumber: nil,
            windowTitle: nil,
            web: nil,
            capturedAt: now
        )

        guard AXIsProcessTrusted() else { return appOnly }

        let appElement = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(appElement, 0.25)
        urlFinder.prepare(appElement: appElement, pid: pid, bundleIdentifier: bundleIdentifier)

        guard let window = axElement(appElement, "AXFocusedWindow") else { return appOnly }

        let title = cleanTitle(axString(window, "AXTitle"))
        let frame = axFrame(window)
        let match = findWindow(pid: pid, axTitle: title, axFrame: frame)
        let effectiveTitle = title ?? cleanTitle(match?.title)

        // Ignore private browsing windows entirely. Chrome includes
        // "(Incognito)" in its window title even for ordinary pages, and uses
        // "New Incognito Tab" for a fresh incognito tab.
        if PrivateWindowDetector.isPrivateWindowTitle(effectiveTitle) {
            return nil
        }

        if match == nil, effectiveTitle == nil {
            // Desktop or a transient non-window element; treat as app-level.
            return appOnly
        }

        let focusedElement = axElement(appElement, "AXFocusedUIElement")
        let rawURL = urlFinder.findURL(
            window: window,
            focusedElement: focusedElement,
            bundleIdentifier: bundleIdentifier,
            appName: appName
        )
        let web = rawURL.flatMap { WebContextParser.parse($0) }

        return FocusContext(
            bundleIdentifier: bundleIdentifier,
            appName: appName,
            pid: pid,
            windowNumber: match?.number,
            windowTitle: effectiveTitle,
            web: web,
            capturedAt: now
        )
    }

    // MARK: - Matching AX window to CGWindowID

    private func findWindow(pid: pid_t, axTitle: String?, axFrame: CGRect?) -> WindowMatch? {
        guard let infoList = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return nil
        }

        var best: (score: Double, number: UInt32, title: String?)?
        var order = 0

        for info in infoList {
            defer { order += 1 }

            guard let ownerPID = (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value,
                  ownerPID == pid else { continue }
            guard let layer = (info[kCGWindowLayer as String] as? NSNumber)?.intValue, layer == 0 else { continue }
            guard let number = (info[kCGWindowNumber as String] as? NSNumber)?.uint32Value else { continue }
            guard let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let x = (boundsDict["X"] as? NSNumber)?.doubleValue,
                  let y = (boundsDict["Y"] as? NSNumber)?.doubleValue,
                  let width = (boundsDict["Width"] as? NSNumber)?.doubleValue,
                  let height = (boundsDict["Height"] as? NSNumber)?.doubleValue else { continue }
            guard width >= 50, height >= 50 else { continue }

            let alpha = (info[kCGWindowAlpha as String] as? NSNumber)?.doubleValue ?? 1
            guard alpha > 0.01 else { continue }

            let bounds = CGRect(x: x, y: y, width: width, height: height)
            let cgTitle = cleanTitle(info[kCGWindowName as String] as? String)

            var score = 0.0
            if let axTitle, let cgTitle {
                if axTitle == cgTitle {
                    score += 1000
                } else if axTitle.localizedCaseInsensitiveContains(cgTitle)
                            || cgTitle.localizedCaseInsensitiveContains(axTitle) {
                    score += 400
                }
            }
            if let axFrame {
                let overlap = intersectionOverUnion(axFrame, bounds)
                score += overlap * 500
                let originDelta = abs(axFrame.origin.x - bounds.origin.x) + abs(axFrame.origin.y - bounds.origin.y)
                score -= originDelta * 0.5
            }
            score -= Double(order) * 0.1

            if best == nil || score > best!.score {
                best = (score, number, cgTitle)
            }
        }

        guard let best else { return nil }
        return WindowMatch(number: best.number, title: best.title)
    }

    private func intersectionOverUnion(_ lhs: CGRect, _ rhs: CGRect) -> Double {
        let intersection = lhs.intersection(rhs)
        if intersection.isNull || intersection.isEmpty { return 0 }
        let intersectionArea = Double(intersection.width * intersection.height)
        let unionArea = Double(lhs.width * lhs.height + rhs.width * rhs.height) - intersectionArea
        guard unionArea > 0 else { return 0 }
        return max(0, intersectionArea / unionArea)
    }

    private func cleanTitle(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
