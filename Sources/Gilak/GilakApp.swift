import AppKit
import SwiftUI

@main
struct GilakApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(openMain: appDelegate.showMainWindow)
                .environmentObject(appDelegate.coordinator)
        } label: {
            MenuBarLabel()
                .environmentObject(appDelegate.coordinator)
        }
        .menuBarExtraStyle(.menu)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let coordinator = AppCoordinator()
    private var mainWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator.start()
        showMainWindow(.dashboard)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow(coordinator.selectedSection)
        return false
    }

    func showMainWindow(_ section: SidebarSection) {
        coordinator.selectedSection = section
        let window = mainWindow ?? makeMainWindow()
        mainWindow = window

        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
        }
        NSApp.activate()
        if window.isMiniaturized {
            window.deminiaturize(nil)
        }
        window.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, window === mainWindow else { return }
        mainWindow = nil

        // Finish closing the window before returning to the menu bar.
        DispatchQueue.main.async { [weak self] in
            guard let self, self.mainWindow == nil else { return }
            NSApp.setActivationPolicy(.accessory)
        }
    }

    private func makeMainWindow() -> NSWindow {
        let content = MainWindowView()
            .environmentObject(coordinator)
            .tint(Theme.accent)
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1140, height: 760),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.contentViewController = NSHostingController(rootView: content)
        window.setContentSize(NSSize(width: 1140, height: 760))
        window.title = "Gilak"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("GilakMainWindow")
        return window
    }
}
