import GilakCore
import SwiftUI

struct SidebarView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        ZStack {
            VisualEffectView(material: .sidebar, blendingMode: .behindWindow)
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 0) {
                brand
                    .padding(.horizontal, 18)
                    .padding(.top, 48)

                VStack(spacing: 4) {
                    ForEach(SidebarSection.allCases) { section in
                        navButton(section)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 28)

                Spacer(minLength: 16)

                MiniStatusCard()
                    .padding(.horizontal, 12)
                    .padding(.bottom, 14)
            }
        }
    }

    private var brand: some View {
        HStack(spacing: 11) {
            AppLogoView(size: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text("Gilak")
                    .font(.system(size: 17, weight: .bold, design: .rounded))
                Text("Keyboard memory")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func navButton(_ section: SidebarSection) -> some View {
        let isSelected = coordinator.selectedSection == section
        return Button {
            coordinator.selectedSection = section
        } label: {
            HStack(spacing: 10) {
                Image(systemName: section.systemImage)
                    .font(.system(size: 13.5, weight: .semibold))
                    .frame(width: 20)
                Text(section.title)
                    .font(.system(size: 13, weight: .medium))
                Spacer(minLength: 4)
                if section == .rules, !coordinator.rules.isEmpty {
                    Text("\(coordinator.rules.count)")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.primary.opacity(isSelected ? 0.0 : 0.08)))
                }
            }
            .foregroundStyle(isSelected ? Theme.accent : Color.primary.opacity(0.82))
            .padding(.horizontal, 11)
            .padding(.vertical, 9)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(isSelected ? Theme.accent.opacity(0.13) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

struct MiniStatusCard: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                Circle()
                    .fill(statusTint)
                    .frame(width: 7, height: 7)
                Text(statusTitle)
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    coordinator.settings.isEnabled.toggle()
                } label: {
                    Image(systemName: coordinator.settings.isEnabled ? "pause.fill" : "play.fill")
                        .font(.system(size: 9.5, weight: .bold))
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.primary.opacity(0.07)))
                }
                .buttonStyle(.plain)
                .help(coordinator.settings.isEnabled ? "Pause monitoring" : "Resume monitoring")
            }

            if let source = coordinator.currentSource {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(LayoutTint.color(for: source.shortCode).opacity(0.16))
                        Text(source.flag)
                            .font(.system(size: 20))
                    }
                    .frame(width: 36, height: 36)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(source.name)
                            .font(.system(size: 12.5, weight: .semibold))
                            .lineLimit(1)
                        Text(coordinator.activeContext?.compactName ?? "No context yet")
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
            } else {
                Text("No keyboard layout detected")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.primary.opacity(0.055))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }

    private var statusTitle: String {
        if !coordinator.settings.isEnabled { return "PAUSED" }
        if !coordinator.accessibilityGranted { return "LIMITED ACCESS" }
        return "MONITORING"
    }

    private var statusTint: Color {
        if !coordinator.settings.isEnabled { return .secondary }
        return coordinator.accessibilityGranted ? Theme.mint : Theme.amber
    }
}

// MARK: - Dashboard

struct DashboardView: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(
                    title: "Overview",
                    subtitle: "Every window. Every chat. The right keyboard layout."
                ) {
                    HStack(spacing: 10) {
                        StatusPill(title: statusTitle, tint: statusTint, systemImage: statusIcon)
                        Button {
                            coordinator.settings.isEnabled.toggle()
                        } label: {
                            Label(
                                coordinator.settings.isEnabled ? "Pause" : "Resume",
                                systemImage: coordinator.settings.isEnabled ? "pause.fill" : "play.fill"
                            )
                            .font(.system(size: 12, weight: .semibold))
                        }
                        .buttonStyle(.bordered)
                        .help(coordinator.settings.isEnabled ? "Stop switching and learning" : "Resume switching and learning")
                    }
                }

                if !coordinator.accessibilityGranted {
                    PermissionBanner()
                }

                ActiveContextCard()
                StatsRow()

                HowItWorksCard()
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 28)
            .frame(maxWidth: 1120, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    private var statusTitle: String {
        if !coordinator.settings.isEnabled { return "Paused" }
        if !coordinator.accessibilityGranted { return "Limited mode" }
        return "Monitoring"
    }

    private var statusTint: Color {
        if !coordinator.settings.isEnabled { return .secondary }
        return coordinator.accessibilityGranted ? Theme.mint : Theme.amber
    }

    private var statusIcon: String? {
        if !coordinator.settings.isEnabled { return "pause.fill" }
        if !coordinator.accessibilityGranted { return "exclamationmark.triangle.fill" }
        return nil
    }
}

struct PermissionBanner: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                Circle()
                    .fill(Theme.amber.opacity(0.17))
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.amber)
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 5) {
                Text(PermissionGuidance.bannerTitle)
                    .font(.system(size: 14, weight: .semibold))
                Text(PermissionGuidance.bannerBody)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .lineSpacing(1.5)
                    .fixedSize(horizontal: false, vertical: true)
                if let note = PermissionGuidance.bannerNote {
                    HStack(alignment: .top, spacing: 5) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.top, 1.5)
                        Text(note)
                            .font(.system(size: 11.5, weight: .medium))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundStyle(Theme.amber)
                }
            }

            Spacer(minLength: 8)

            VStack(spacing: 7) {
                Button(PermissionGuidance.primaryButtonTitle) {
                    coordinator.requestAccessibility()
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)

                Button("Open Settings") {
                    coordinator.openAccessibilitySettings()
                }
                .buttonStyle(.bordered)
            }
            .fixedSize()
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Theme.amber.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(Theme.amber.opacity(0.28), lineWidth: 1)
        )
    }
}

struct ActiveContextCard: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            if let context = coordinator.activeContext {
                contextHeader(context)
                DividerLine()
                memoryFooter(context)
            } else {
                waitingState
            }
        }
        .card(padding: 20)
    }

    private func contextHeader(_ context: FocusContext) -> some View {
        HStack(alignment: .top, spacing: 15) {
            AppIconView(bundleIdentifier: context.bundleIdentifier, size: 52)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    Text(context.appName)
                        .font(.system(size: 17, weight: .semibold))
                        .lineLimit(1)
                    ScopeBadge(scope: context.primaryScope, overrideTitle: context.scopeDescription)
                    if coordinator.contextIsSuspended && coordinator.settings.isEnabled {
                        Text("LAST ACTIVE")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.4)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.primary.opacity(0.07)))
                            .foregroundStyle(.secondary)
                    }
                }

                if let web = context.web {
                    Text(web.displayTitle)
                        .font(.system(size: 14, weight: .medium))
                        .lineLimit(1)
                    HStack(spacing: 5) {
                        Image(systemName: "link")
                            .font(.system(size: 10, weight: .semibold))
                        Text(web.rawURL)
                            .font(.system(size: 11.5, design: .monospaced))
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .foregroundStyle(.secondary)
                } else if let title = context.windowTitle, !title.isEmpty {
                    Text(title)
                        .font(.system(size: 13.5, weight: .medium))
                        .lineLimit(1)
                    Text(windowDetail(context))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                } else {
                    Text(PermissionGuidance.appLevelContextHint)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 12)

            LayoutIdentityView(
                source: coordinator.currentSource,
                fallbackName: coordinator.currentRule?.layoutName,
                unavailable: coordinator.isActiveRuleUnavailable
            )
            .frame(maxWidth: 270)
        }
    }

    private func memoryFooter(_ context: FocusContext) -> some View {
        HStack(spacing: 10) {
            Image(systemName: memoryIcon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(memoryTint)
                .frame(width: 18)

            VStack(alignment: .leading, spacing: 1) {
                Text(memoryTitle(context))
                    .font(.system(size: 12.5, weight: .semibold))
                Text(memorySubtitle(context))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 10)

            if !coordinator.accessibilityGranted {
                Button(PermissionGuidance.usesScopedOverrideFlow ? "Set Up Access" : "Enable full memory") {
                    coordinator.requestAccessibility()
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.accent)
            } else if let rule = coordinator.currentRule, coordinator.activeRuleOrigin != .none {
                Button("Edit rule") {
                    coordinator.selectedRulesScope = rule.scope
                    coordinator.selectedSection = .rules
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.accent)
            }
        }
    }

    private var waitingState: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Theme.accent.opacity(0.12))
                Image(systemName: "keyboard")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Theme.accent)
            }
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 3) {
                Text("Waiting for your first app")
                    .font(.system(size: 15, weight: .semibold))
                Text("Switch to Terminal, Finder, Chrome, or Telegram. Gilak starts learning as soon as another app is focused.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
    }

    private var memoryIcon: String {
        if !coordinator.settings.isEnabled { return "pause.circle" }
        if coordinator.contextIsSuspended { return "keyboard" }
        if coordinator.isActiveRuleUnavailable { return "exclamationmark.triangle.fill" }
        return coordinator.activeRuleOrigin.systemImage
    }

    private var memoryTint: Color {
        if !coordinator.settings.isEnabled || coordinator.contextIsSuspended { return .secondary }
        if coordinator.isActiveRuleUnavailable { return Theme.amber }
        switch coordinator.activeRuleOrigin {
        case .web: return Theme.accent
        case .window: return Theme.cyan
        case .appFallback: return Theme.purple
        case .learned: return Theme.amber
        case .manual: return Theme.mint
        case .none: return .secondary
        }
    }

    private func memoryTitle(_ context: FocusContext) -> String {
        if !coordinator.settings.isEnabled {
            return "Monitoring is paused"
        }
        if coordinator.contextIsSuspended {
            return "No managed context right now"
        }
        if coordinator.isActiveRuleUnavailable {
            return "Saved \(coordinator.currentRule?.layoutName ?? "layout") isn't installed"
        }

        let noun = scopeNoun(context)
        switch coordinator.activeRuleOrigin {
        case .web:
            return context.web?.isTelegramChat == true
                ? "Remembered for this chat"
                : "Remembered for this web page"
        case .window:
            return "Remembered for this window"
        case .appFallback:
            return "Using the \(context.appName) app fallback"
        case .learned:
            return "First visit — learned \(coordinator.currentSource?.name ?? "layout")"
        case .manual:
            return "Updated for this \(noun)"
        case .none:
            return "No saved layout for this \(noun)"
        }
    }

    private func memorySubtitle(_ context: FocusContext) -> String {
        if !coordinator.settings.isEnabled {
            return "Click Resume to restore saved layouts for this context."
        }
        if coordinator.contextIsSuspended {
            return "Gilak, transient UI, and browser incognito/private windows are ignored. Switch to a normal app to resume."
        }
        if coordinator.isActiveRuleUnavailable {
            return "Gilak kept \(coordinator.currentSource?.name ?? "the current layout"). Install the saved layout or pick another in Layout Rules."
        }

        let noun = scopeNoun(context)
        switch coordinator.activeRuleOrigin {
        case .web, .window, .appFallback:
            let saved = coordinator.currentRule?.layoutName ?? coordinator.currentSource?.name ?? "layout"
            let updated = coordinator.currentRule.map { TimeFormat.relative($0.updatedAt) } ?? "just now"
            switch coordinator.activeRuleOrigin {
            case .appFallback:
                return "No window-specific rule yet · fallback \(saved) · saved \(updated)"
            default:
                return "Saved layout \(saved) · updated \(updated)"
            }
        case .learned, .manual:
            let saved = coordinator.currentRule?.layoutName ?? coordinator.currentSource?.name ?? "layout"
            return "Saved \(saved) · change the layout once and Gilak remembers it for this \(noun)."
        case .none:
            return "Change the keyboard layout to save one for this \(noun)."
        }
    }

    private func scopeNoun(_ context: FocusContext) -> String {
        if let web = context.web {
            return web.isTelegramChat ? "chat" : "web page"
        }
        if context.windowNumber != nil { return "window" }
        return "app"
    }

    private func windowDetail(_ context: FocusContext) -> String {
        if let number = context.windowNumber {
            return "\(context.appName) · Window #\(number)"
        }
        return "App-level context"
    }
}

struct StatsRow: View {
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        HStack(spacing: 16) {
            StatCard(
                icon: "globe",
                tint: Theme.accent,
                value: count(.web),
                title: "Web apps & chats",
                caption: "Per-URL sub-context"
            )
            StatCard(
                icon: "macwindow",
                tint: Theme.cyan,
                value: count(.window),
                title: "Open windows",
                caption: "Per-window memory"
            )
            StatCard(
                icon: "app.badge",
                tint: Theme.purple,
                value: count(.app),
                title: "App fallbacks",
                caption: "Defaults for new windows"
            )
        }
    }

    private func count(_ scope: ContextScope) -> Int {
        coordinator.rules.values.filter { $0.scope == scope }.count
    }
}

struct StatCard: View {
    let icon: String
    let tint: Color
    let value: Int
    let title: String
    let caption: String

    var body: some View {
        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(tint.opacity(0.14))
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 40, height: 40)

            VStack(alignment: .leading, spacing: 1) {
                Text("\(value)")
                    .font(.system(size: 23, weight: .bold, design: .rounded))
                    .monospacedDigit()
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                Text(caption)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .card(padding: 15)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct HowItWorksCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Text("How it works")
                .font(.system(size: 15, weight: .semibold))

            StepRow(
                number: 1,
                tint: Theme.accent,
                icon: "macwindow",
                title: "Focus any window or chat",
                detail: "Gilak watches the active window, browser tab, and web-app URL."
            )
            StepRow(
                number: 2,
                tint: Theme.amber,
                icon: "keyboard",
                title: "Switch layout once",
                detail: "The layout is saved to that chat or window — and as the app fallback."
            )
            StepRow(
                number: 3,
                tint: Theme.mint,
                icon: "arrow.triangle.2.circlepath",
                title: "Come back later",
                detail: "Your saved layout is restored automatically, including when you switch chats."
            )

            Spacer(minLength: 0)

            HStack(spacing: 6) {
                Image(systemName: "lock.shield.fill")
                Text("100% local · no network · no analytics · no activity history")
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .padding(.top, 2)
        }
        .card(padding: 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct StepRow: View {
    let number: Int
    let tint: Color
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(tint.opacity(0.13))
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text("\(number). \(title)")
                    .font(.system(size: 12.5, weight: .semibold))
                Text(detail)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
