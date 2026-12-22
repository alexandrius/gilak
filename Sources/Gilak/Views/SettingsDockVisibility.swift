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
        if NSApp.activationPolicy() != policy {
            NSApp.setActivationPolicy(policy)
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
