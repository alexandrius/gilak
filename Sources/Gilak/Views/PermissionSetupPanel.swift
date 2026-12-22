import AppKit
import SwiftUI

@MainActor
final class PermissionSetupPanel {
    private var window: NSPanel?

    func show(openSettings: @escaping () -> Void) {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }

        var guide = PermissionSetupPanelContent(
            appURL: Bundle.main.bundleURL,
            openSettings: openSettings
        )
        let content = NSHostingView(rootView: guide)
        let panel = window ?? NSPanel(
            contentRect: .zero,
            styleMask: [.titled, .closable, .utilityWindow, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "Gilak Access Setup"
        panel.contentView = content
        panel.setContentSize(content.fittingSize)
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]

        let settings = Self.systemSettingsFrame()
        let screen = settings.flatMap { frame in
            NSScreen.screens.first { $0.frame.contains(CGPoint(x: frame.midX, y: frame.midY)) }
        } ?? NSApp.keyWindow?.screen ?? NSScreen.main
        if let screen {
            let placement = Self.placement(size: panel.frame.size, settings: settings, visible: screen.visibleFrame)
            guide.arrow = placement.arrow
            content.rootView = guide
            panel.setFrameOrigin(placement.origin)
        } else {
            panel.center()
        }

        window = panel
        panel.orderFrontRegardless()
    }

    func close() {
        window?.orderOut(nil)
    }

    static func placement(size: CGSize, settings: CGRect?, visible: CGRect) -> (origin: CGPoint, arrow: String) {
        let gap: CGFloat = 16
        let minX = visible.minX + gap
        let maxX = max(minX, visible.maxX - size.width - gap)
        let minY = visible.minY + gap
        let maxY = max(minY, visible.maxY - size.height - gap)
        if let settings {
            let alignedY = min(maxY, max(minY, settings.midY - size.height / 2))
            if settings.maxX + gap <= maxX {
                return (CGPoint(x: settings.maxX + gap, y: alignedY), "arrow.left")
            }
            if settings.minX - size.width - gap >= minX {
                return (CGPoint(x: settings.minX - size.width - gap, y: alignedY), "arrow.right")
            }
            let alignedX = min(maxX, max(minX, settings.midX - size.width / 2))
            if settings.minY - size.height - gap >= minY {
                return (CGPoint(x: alignedX, y: settings.minY - size.height - gap), "arrow.up")
            }
            if settings.maxY + gap <= maxY {
                return (CGPoint(x: alignedX, y: settings.maxY + gap), "arrow.down")
            }
        }
        return (CGPoint(x: maxX, y: minY), "arrow.up.left")
    }

    private static func systemSettingsFrame() -> CGRect? {
        guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.systempreferences").first?.processIdentifier,
              let top = NSScreen.screens.first?.frame.maxY,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return nil }

        for window in windows where window[kCGWindowOwnerPID as String] as? Int32 == pid
            && window[kCGWindowLayer as String] as? Int == 0 {
            if let bounds = window[kCGWindowBounds as String] as? [String: CGFloat],
               let x = bounds["X"], let y = bounds["Y"], let width = bounds["Width"], let height = bounds["Height"],
               width >= 360, height >= 280 {
                return CGRect(x: x, y: top - y - height, width: width, height: height)
            }
        }
        return nil
    }
}

private struct PermissionSetupPanelContent: View {
    let appURL: URL
    let openSettings: () -> Void
    var arrow = "arrow.up.left"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Window & chat access")
                    .font(.headline)
                Text(PermissionGuidance.settingsPath)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 14) {
                if arrow == "arrow.left" || arrow == "arrow.up.left" { directionArrow }
                dragTile
                if arrow != "arrow.left" && arrow != "arrow.up.left" { directionArrow }
            }

            Text("Drop the icon into the app list in System Settings. You can also click + and choose Gilak.app.")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)

            Text(PermissionGuidance.permissionConfirmation)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                Button("Show in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([appURL])
                }
                Spacer()
                Button("Open System Settings", action: openSettings)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(16)
        .frame(width: 350)
        .tint(Theme.accent)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var dragTile: some View {
        HStack(spacing: 12) {
            AppLogoView(size: 54)
            VStack(alignment: .leading, spacing: 3) {
                Text("Gilak.app")
                    .font(.system(size: 13, weight: .semibold))
                Text("Drag to add")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
        }
        .padding(10)
        .background(Theme.accent.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
        .overlay {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(Theme.accent.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [5, 3]))
        }
        .contentShape(Rectangle())
        .onDrag {
            NSItemProvider(object: appURL as NSURL)
        } preview: {
            AppLogoView(size: 60).padding(8)
        }
        .accessibilityElement(children: .combine)
    }

    private var directionArrow: some View {
        Image(systemName: arrow)
            .font(.system(size: 30, weight: .bold))
            .foregroundStyle(Theme.accent)
            .frame(width: 48, height: 48)
            .background(Theme.accent.opacity(0.10), in: Circle())
            .accessibilityHidden(true)
    }
}
