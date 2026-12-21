import GilakCore
import SwiftUI

struct RulesView: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    @State private var searchText = ""
    @State private var showForgetAll = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                PageHeader(
                    title: "Layout Rules",
                    subtitle: "Saved layouts by web sub-URL, open window, and app fallback."
                ) {
                    Button(role: .destructive) {
                        showForgetAll = true
                    } label: {
                        Label("Forget All", systemImage: "trash")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(.bordered)
                    .disabled(coordinator.rules.isEmpty)
                }

                controls

                if filteredRules.isEmpty {
                    emptyState
                } else {
                    VStack(spacing: 0) {
                        let items = filteredRules
                        ForEach(Array(items.enumerated()), id: \.element.id) { index, rule in
                            RuleRow(rule: rule)
                            if index < items.count - 1 {
                                DividerLine()
                                    .padding(.leading, 63)
                                    .padding(.trailing, 12)
                            }
                        }
                    }
                    .card(padding: 6)
                }

                scopeFooter
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 28)
            .frame(maxWidth: 1120, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .alert("Forget all saved rules?", isPresented: $showForgetAll) {
            Button("Cancel", role: .cancel) {}
            Button("Forget Everything", role: .destructive) {
                coordinator.resetAllData()
            }
        } message: {
            Text("This removes every web, window, and app layout rule. Installed keyboard layouts are not changed.")
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Picker("Scope", selection: $coordinator.selectedRulesScope) {
                Text("Web · \(count(.web))").tag(ContextScope.web)
                Text("Windows · \(count(.window))").tag(ContextScope.window)
                Text("Apps · \(count(.app))").tag(ContextScope.app)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(maxWidth: 420)

            Spacer(minLength: 12)

            SearchField(placeholder: "Search rules", text: $searchText)
                .frame(width: 240)
        }
    }

    private var emptyState: some View {
        Group {
            if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                EmptyStateView(
                    systemImage: "magnifyingglass",
                    title: "No matching rules",
                    message: "No \(coordinator.selectedRulesScope.pluralTitle.lowercased()) match “\(searchText)”.",
                    tint: .secondary
                )
            } else {
                switch coordinator.selectedRulesScope {
                case .web:
                    EmptyStateView(
                        systemImage: "globe",
                        title: "No web page rules yet",
                        message: "Open a website or a Telegram chat and change the keyboard layout once. Each chat or routed URL is remembered separately, across browsers.",
                        tint: Theme.accent
                    )
                case .window:
                    EmptyStateView(
                        systemImage: "macwindow",
                        title: "No window rules yet",
                        message: "Focus a window in Terminal, Finder, or any other app. Its first layout is learned automatically; changing the layout updates this window's rule.",
                        tint: Theme.cyan
                    )
                case .app:
                    EmptyStateView(
                        systemImage: "app.badge",
                        title: "No app fallbacks yet",
                        message: "Use a native app and Gilak stores a fallback layout for it. New windows inherit that fallback until they get a window rule of their own.",
                        tint: Theme.purple
                    )
                }
            }
        }
        .card(padding: 4)
    }

    private var scopeFooter: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "info.circle.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(coordinator.selectedRulesScope.tint)
                .padding(.top, 1)
            Text(footerText)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    private var footerText: String {
        switch coordinator.selectedRulesScope {
        case .web:
            return "Web rules use host + path + #fragment and ignore query strings. On web.telegram.org every chat hash (for example #-1001234567890 or #@username) gets its own rule, shared between Chrome, the installed Telegram Web app, and other browsers. Chrome tabs are keyed by URL, including New Tab (chrome://newtab/); tabs with the exact same URL share one rule."
        case .window:
            return "Window rules are keyed by app bundle id + window id (CGWindowID). They apply while that window is open and take priority over the app fallback. After an app relaunches, new windows get new ids and start from the app fallback."
        case .app:
            return "App fallbacks are the default layout for an app. They are used when a window has no rule yet, and when an app does not expose separate window ids. Changing the layout in a native window updates both that window's rule and its app fallback; web chats never overwrite the fallback."
        }
    }

    private var filteredRules: [StoredRule] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let items = coordinator.rules(in: coordinator.selectedRulesScope)
        guard !query.isEmpty else { return items }
        return items.filter { rule in
            rule.displayName.lowercased().contains(query)
                || rule.detail.lowercased().contains(query)
                || (rule.layoutName ?? "").lowercased().contains(query)
                || (rule.host ?? "").lowercased().contains(query)
                || (rule.appName ?? "").lowercased().contains(query)
        }
    }

    private func count(_ scope: ContextScope) -> Int {
        coordinator.rules.values.filter { $0.scope == scope }.count
    }
}

struct RuleRow: View {
    @EnvironmentObject private var coordinator: AppCoordinator
    let rule: StoredRule

    var body: some View {
        let source = coordinator.layoutSource(for: rule)

        HStack(spacing: 13) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(rule.scope.tint.opacity(0.13))
                Image(systemName: iconName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(rule.scope.tint)
            }
            .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 3) {
                Text(rule.displayName)
                    .font(.system(size: 13.5, weight: .semibold))
                    .lineLimit(1)
                Text(rule.detail)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }

            Spacer(minLength: 10)

            Text("Updated \(TimeFormat.relative(rule.updatedAt))")
                .font(.system(size: 10.5))
                .foregroundStyle(.tertiary)
                .frame(width: 96, alignment: .trailing)
                .lineLimit(1)

            Menu {
                ForEach(coordinator.availableLayouts) { layout in
                    Button {
                        coordinator.setRuleLayout(ruleID: rule.id, layoutID: layout.id)
                    } label: {
                        Text("\(layout.flag)  \(layout.name)\(layout.id == rule.layoutID ? "  ✓" : "")")
                    }
                }

                if source == nil {
                    Divider()
                    Text("\(rule.layoutName ?? rule.layoutID) — not installed")
                }

                Divider()
                Button("Forget Rule", role: .destructive) {
                    coordinator.deleteRule(id: rule.id)
                }
            } label: {
                HStack(spacing: 5) {
                    LayoutBadge(source: source, fallbackName: rule.layoutName)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 3)
                .contentShape(Rectangle())
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()

            Button {
                coordinator.deleteRule(id: rule.id)
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Forget this rule")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var iconName: String {
        switch rule.scope {
        case .web:
            if rule.host == "web.telegram.org" { return "bubble.left.and.bubble.right.fill" }
            return "globe"
        case .window:
            return "macwindow"
        case .app:
            return "app.badge"
        }
    }
}
