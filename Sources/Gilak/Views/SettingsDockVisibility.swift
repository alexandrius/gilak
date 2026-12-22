import AppKit
import SwiftUI

/// Connects the main SwiftUI scene to its AppKit window for Dock visibility.
struct SettingsDockVisibility: NSViewRepresentable {
    let windowChanged: (NSWindow?) -> Void

    func makeNSView(context: Context) -> WindowObserver {
        let observer = WindowObserver()
        observer.windowChanged = windowChanged
        return observer
    }

    func updateNSView(_ view: WindowObserver, context: Context) {}

    static func update(for window: NSWindow?, showingSettings: Bool) {
        let visible = window?.isVisible == true && window?.isMiniaturized == false && !NSApp.isHidden
        let policy: NSApplication.ActivationPolicy = showingSettings && visible ? .regular : .accessory
        guard NSApp.activationPolicy() != policy else { return }

        let keepWindowInFront = policy == .accessory && visible && (NSApp.isActive || window?.isKeyWindow == true)
        if NSApp.setActivationPolicy(policy), keepWindowInFront {
            // Becoming an accessory can yield focus to the previous app.
            DispatchQueue.main.async { [weak window] in
                guard let window, window.isVisible, !window.isMiniaturized, !NSApp.isHidden,
                      NSApp.activationPolicy() == .accessory else { return }
                NSApp.activate(ignoringOtherApps: true)
                window.makeKeyAndOrderFront(nil)
                window.orderFrontRegardless()
            }
        }
    }

    final class WindowObserver: NSView {
        var windowChanged: ((NSWindow?) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            windowChanged?(window)
        }
    }
}
