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

    @MainActor
    final class Policy {
        private weak var raisedWindow: NSWindow?
        private var originalLevel: NSWindow.Level = .normal
        private var restoration: Task<Void, Never>?
        private var pendingPolicy: NSApplication.ActivationPolicy?

        func update(for window: NSWindow?, showingSettings: Bool) {
            let visible = window?.isVisible == true && window?.isMiniaturized == false && !NSApp.isHidden
            let policy: NSApplication.ActivationPolicy = showingSettings && visible ? .regular : .accessory
            if pendingPolicy == policy && visible && raisedWindow === window { return }
            if NSApp.activationPolicy() == policy {
                restoreWindowLevel()
                return
            }

            guard visible, let window, NSApp.isActive || window.isKeyWindow || raisedWindow === window else {
                restoreWindowLevel()
                NSApp.setActivationPolicy(policy)
                return
            }

            restoration?.cancel()
            if raisedWindow !== window {
                restoreWindowLevel()
                // Hold the window in front across both directions of the Dock handoff.
                raisedWindow = window
                originalLevel = window.level
                window.level = .floating
            }
            window.orderFrontRegardless()
            pendingPolicy = policy

            restoration = Task { @MainActor [weak self, weak window] in
                // Let WindowServer commit the new level before changing the Dock policy.
                try? await Task.sleep(for: .milliseconds(45))
                guard !Task.isCancelled, let self else { return }
                guard let window, window.isVisible, !window.isMiniaturized, !NSApp.isHidden,
                      NSApp.setActivationPolicy(policy) else {
                    self.restoreWindowLevel()
                    return
                }
                NSApp.activate(ignoringOtherApps: true)
                window.makeKeyAndOrderFront(nil)
                // The policy change and reactivation can arrive on different turns.
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                let keepInFront = window.isVisible && !window.isMiniaturized
                    && !NSApp.isHidden && (NSApp.isActive || window.isKeyWindow)
                self.restoreWindowLevel()
                if keepInFront { window.orderFrontRegardless() }
            }
        }

        private func restoreWindowLevel() {
            restoration?.cancel()
            restoration = nil
            pendingPolicy = nil
            raisedWindow?.level = originalLevel
            raisedWindow = nil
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
