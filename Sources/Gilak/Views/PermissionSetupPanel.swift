import AppKit
import SwiftUI

@MainActor
final class PermissionSetupPanel {
    private var window: NSPanel?

    func show(openSettings: @escaping () -> Void) {
        guard Bundle.main.bundleURL.pathExtension == "app" else { return }

        if let window {
            window.orderFrontRegardless()
            return
        }

        let content = NSHostingView(rootView: PermissionSetupPanelContent(
            appURL: Bundle.main.bundleURL,
            openSettings: openSettings
        ))
        let panel = NSPanel(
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

        if let frame = (NSApp.keyWindow?.screen ?? NSScreen.main)?.visibleFrame {
            // Keep the permission list in the center of the screen clear.
            panel.setFrameOrigin(NSPoint(x: frame.maxX - panel.frame.width - 24, y: frame.minY + 24))
        } else {
            panel.center()
        }

        window = panel
        panel.orderFrontRegardless()
    }

    func close() {
        window?.orderOut(nil)
    }
}

private struct PermissionSetupPanelContent: View {
    let appURL: URL
    let openSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Add Gilak in System Settings")
                    .font(.headline)
                Text(PermissionGuidance.settingsPath)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            dragTile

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
        .frame(width: 370)
        .tint(Theme.accent)
    }

    private var dragTile: some View {
        HStack(spacing: 12) {
            AppLogoView(size: 46)
            VStack(alignment: .leading, spacing: 3) {
                Text("Drag Gilak.app into the app list")
                    .font(.system(size: 13, weight: .semibold))
                Text("You can also click + and choose Gilak.app.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 4)
            Image(systemName: "arrow.up.right")
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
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
}
