import GilakCore
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @State private var showResetConfirm = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(
                    title: "Settings",
                    subtitle: "Tune what Gilak remembers and how it watches for changes."
                )

                settingsCard(title: "Updates", icon: "arrow.clockwise.circle.fill", tint: Theme.accent) {
                    updateRow
                }

                settingsCard(title: "Memory", icon: "brain.head.profile", tint: Theme.accent) {
                    SettingToggleRow(
                        title: "Monitoring",
                        detail: "Pause to stop all switching and learning. Current layouts stay untouched.",
                        isOn: settingBinding(\.isEnabled)
                    )

                    cardDivider

                    SettingToggleRow(
                        title: "Remember web apps by URL",
                        detail: "Separates Telegram chats, routes, and other web-app pages. Takes priority over window and app rules and works across browsers.",
                        isOn: settingBinding(\.rememberWebContexts)
                    )

                    cardDivider

                    SettingToggleRow(
                        title: "Remember each window",
                        detail: "Each open window keeps its own layout. Needs \(PermissionGuidance.paneName) access to read window ids.",
                        isOn: settingBinding(\.rememberPerWindow)
                    )

                    cardDivider

                    SettingToggleRow(
                        title: "Use app fallback for new windows",
                        detail: "New windows inherit the app's last native layout until you set a window-specific one.",
                        isOn: settingBinding(\.applyAppFallback)
                    )
                }

                settingsCard(title: "Detection & Permissions", icon: "eye.fill", tint: Theme.cyan) {
                    permissionRow

                    if !coordinator.accessibilityGranted {
                        setupGuide
                            .padding(.top, 12)
                    }

                    cardDivider

                    HStack(alignment: .center, spacing: 16) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Check for changes")
                                .font(.system(size: 13, weight: .semibold))
                            Text("How often Gilak reads the focused window and URL. Layout changes are event-driven and detected immediately.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 12)
                        Picker("Check frequency", selection: settingBinding(\.pollInterval)) {
                            Text("Fast · 0.25s").tag(0.25)
                            Text("Balanced · 0.4s").tag(0.4)
                            Text("Saver · 0.8s").tag(0.8)
                        }
                        .labelsHidden()
                        .pickerStyle(.segmented)
                        .frame(width: 292)
                    }

                    cardDivider

                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.top, 2)
                        Text(PermissionGuidance.privacyNote)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                            .lineSpacing(1.5)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                settingsCard(title: "General", icon: "gearshape.fill", tint: Theme.purple) {
                    SettingToggleRow(
                        title: "Launch at login",
                        detail: "Start Gilak automatically when you log in. Uses the macOS Login Items service.",
                        isOn: Binding(
                            get: { coordinator.launchAtLoginEnabled },
                            set: { coordinator.setLaunchAtLogin($0) }
                        )
                    )

                    if let message = coordinator.launchAtLoginMessage, !message.isEmpty {
                        HStack(spacing: 7) {
                            Image(systemName: "info.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.amber)
                            Text(message)
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Open Login Items") {
                                LaunchAtLoginManager.openLoginItemsSettings()
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(Theme.accent)
                        }
                        .padding(.top, 10)
                    }

                    cardDivider

                    HStack(alignment: .center, spacing: 16) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Menu bar indicator")
                                .font(.system(size: 13, weight: .semibold))
                            Text("The menu bar shows the currently selected layout code, for example “EN”, “GE”, or “RU”. Click it to see the full layout and context, pause, open Gilak, or quit.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer(minLength: 12)
                        Text(coordinator.menuBarLayoutCode)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(Color.primary.opacity(0.06)))
                    }
                }

                settingsCard(title: "Data & Privacy", icon: "externaldrive.fill", tint: Theme.mint) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Text("\(coordinator.rules.count) saved rules")
                                .font(.system(size: 13, weight: .semibold))
                            Spacer()
                        }

                        HStack(spacing: 8) {
                            Image(systemName: "doc.text.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                            Text(coordinator.dataFileURL.path)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .textSelection(.enabled)
                            Spacer(minLength: 8)
                            Button("Reveal") {
                                coordinator.revealDataFolder()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }

                        HStack(spacing: 10) {
                            Text("Layout rules stay on this Mac. Check for Updates contacts GitHub on request. Gilak has no analytics or activity history.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button(role: .destructive) {
                                showResetConfirm = true
                            } label: {
                                Label("Reset All Memory…", systemImage: "trash")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .buttonStyle(.bordered)
                            .disabled(coordinator.rules.isEmpty)
                        }
                    }
                }

                footer
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 28)
            .frame(maxWidth: 860, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .alert("Reset all memory?", isPresented: $showResetConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Reset Everything", role: .destructive) {
                coordinator.resetAllData()
            }
        } message: {
            Text("This removes every saved web, window, and app layout rule on this Mac. Installed keyboard layouts are not changed.")
        }
    }

    // MARK: - Subviews

    private var updateRow: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                if let version = coordinator.appVersion {
                    Text("Gilak \(version) installed")
                        .font(.system(size: 13, weight: .semibold))
                }
                Text(coordinator.updateStatus.detail)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if case .available(let update) = coordinator.updateStatus {
                Link("View Release", destination: update.releaseURL)
                    .buttonStyle(.borderedProminent)
            }
            Button("Check for Updates") { coordinator.checkForUpdates() }
                .buttonStyle(.bordered)
                .disabled(coordinator.updateStatus == .checking)
        }
    }

    private var permissionRow: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill((coordinator.accessibilityGranted ? Theme.mint : Theme.amber).opacity(0.15))
                Image(systemName: coordinator.accessibilityGranted ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(coordinator.accessibilityGranted ? Theme.mint : Theme.amber)
            }
            .frame(width: 36, height: 36)

            VStack(alignment: .leading, spacing: 3) {
                Text(PermissionGuidance.settingsRowTitle)
                    .font(.system(size: 13, weight: .semibold))
                Text(coordinator.accessibilityGranted
                     ? PermissionGuidance.settingsGrantedDetail
                     : PermissionGuidance.settingsDeniedDetail)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 12)

            if coordinator.accessibilityGranted {
                if PermissionGuidance.usesScopedOverrideFlow {
                    Button("Manage Apps…") {
                        coordinator.openAccessibilitySettings()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
                StatusPill(title: "Granted", tint: Theme.mint, systemImage: "checkmark")
            } else {
                Button(PermissionGuidance.primaryButtonTitle) {
                    coordinator.requestAccessibility()
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
            }
        }
    }

    private var setupGuide: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("How to grant access")
                .font(.system(size: 12, weight: .semibold))

            ForEach(Array(PermissionGuidance.setupSteps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 8) {
                    Text("\(index + 1)")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(Theme.accent.opacity(0.14)))

                    Text(step)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineSpacing(1.5)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    private var footer: some View {
        HStack(spacing: 11) {
            AppLogoView(size: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(coordinator.appVersion.map { "Gilak \($0)" } ?? "Gilak")
                    .font(.system(size: 12, weight: .semibold))
                Text("Keyboard layout memory stays on your Mac.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }

    // MARK: - Helpers

    private func settingsCard<Content: View>(
        title: String,
        icon: String,
        tint: Color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(tint.opacity(0.14))
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tint)
                }
                .frame(width: 26, height: 26)
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
            }
            .padding(.bottom, 14)

            content()
        }
        .card(padding: 18)
    }

    private var cardDivider: some View {
        DividerLine()
            .padding(.vertical, 12)
    }

    private func settingBinding<Value>(_ keyPath: WritableKeyPath<AppSettings, Value>) -> Binding<Value> {
        Binding(
            get: { coordinator.settings[keyPath: keyPath] },
            set: { coordinator.settings[keyPath: keyPath] = $0 }
        )
    }
}

struct SettingToggleRow: View {
    let title: String
    let detail: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Text(detail)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 16)
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
        }
    }
}
