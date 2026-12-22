import AppKit
import GilakCore
import SwiftUI

struct MenuBarLabel: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        Text(coordinator.menuBarLayoutCode)
            .font(.system(size: 12, weight: .semibold, design: .monospaced))
            .accessibilityLabel(Text(coordinator.menuBarTitle))
    }
}

struct MenuBarView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if let source = coordinator.currentSource {
            Text("\(source.flag)  \(source.name)")
        }

        Text(menuBarContextLine)

        if let note = statusNote {
            Text(note)
        }

        Divider()

        Toggle(
            "Pause Memory",
            isOn: Binding(
                get: { !coordinator.settings.isEnabled },
                set: { coordinator.settings.isEnabled = !$0 }
            )
        )

        if !coordinator.accessibilityGranted {
            Button(PermissionGuidance.menuActionTitle) {
                coordinator.requestAccessibility()
            }
        }

        Divider()

        Button("Open Gilak") {
            openMain(.dashboard)
        }
        Button("Layout Rules…") {
            openMain(.rules)
        }
        Button("Settings…") {
            openMain(.settings)
        }
        Button("Check for Updates…") {
            openMain(.settings)
            coordinator.checkForUpdates()
        }

        Divider()

        Button("Quit Gilak") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private var menuBarContextLine: String {
        guard let context = coordinator.activeContext else {
            return "No active context"
        }
        let raw: String
        if let web = context.web {
            raw = web.displayTitle
        } else {
            raw = context.appName
        }
        return raw.count > 36 ? String(raw.prefix(35)) + "…" : raw
    }

    private var statusNote: String? {
        if !coordinator.settings.isEnabled {
            return "Monitoring paused"
        }
        if coordinator.contextIsSuspended {
            return "No managed context"
        }
        if coordinator.isActiveRuleUnavailable {
            return "Saved layout isn't installed"
        }
        guard coordinator.currentRule != nil else { return nil }
        switch coordinator.activeRuleOrigin {
        case .web: return "Saved for this web page"
        case .window: return "Saved for this window"
        case .appFallback: return "App fallback layout"
        case .learned: return "First visit — layout learned"
        case .manual: return "Remembered just now"
        case .none: return nil
        }
    }

    private func openMain(_ section: SidebarSection) {
        coordinator.selectedSection = section
        openWindow(id: "main")
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
        }
    }
}
