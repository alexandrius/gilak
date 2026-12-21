import Foundation

public struct RuleResolution: Equatable, Sendable {
    public let rule: StoredRule
    public let origin: RuleOrigin
}

public struct RecordOutcome: Equatable, Sendable {
    public let rule: StoredRule
    public let created: Bool
    public let updatedAppFallbackID: String?
}

/// Pure rule storage and precedence logic.
///
/// Precedence when resolving a context:
///   1. Web app sub-context rule (for example a Telegram chat, or a routed page)
///   2. Window rule (per open window)
///   3. App fallback rule
public struct LayoutMemoryEngine: Equatable, Sendable {
    public var rules: [String: StoredRule]

    public init(rules: [String: StoredRule] = [:]) {
        self.rules = rules
    }

    /// Resolve which saved layout should be used for a context, if any.
    public func resolution(for context: FocusContext, settings: AppSettings) -> RuleResolution? {
        if settings.rememberWebContexts,
           let web = context.web,
           let rule = rules[web.ruleID] {
            return RuleResolution(rule: rule, origin: .web)
        }
        if settings.rememberPerWindow,
           let windowID = context.windowRuleID,
           let rule = rules[windowID] {
            return RuleResolution(rule: rule, origin: .window)
        }
        if settings.applyAppFallback,
           let rule = rules[context.appRuleID] {
            return RuleResolution(rule: rule, origin: .appFallback)
        }
        return nil
    }

    /// The rule that receives a manual layout change for a context.
    public func primaryTarget(for context: FocusContext, settings: AppSettings) -> (id: String, scope: ContextScope) {
        if let web = context.web, settings.rememberWebContexts {
            return (web.ruleID, .web)
        }
        if let windowID = context.windowRuleID, settings.rememberPerWindow {
            return (windowID, .window)
        }
        return (context.appRuleID, .app)
    }

    /// Save a layout for a context.
    ///
    /// - Web contexts update only their web rule. They do not pollute the
    ///   window/app fallback with chat-specific layouts.
    /// - Native window contexts update the window rule and (when app fallback
    ///   is enabled) the app fallback.
    /// - App-level contexts update the app fallback directly.
    @discardableResult
    public mutating func record(
        layoutID: String,
        layoutName: String?,
        for context: FocusContext,
        now: Date = Date(),
        settings: AppSettings
    ) -> RecordOutcome {
        let target = primaryTarget(for: context, settings: settings)
        let existing = rules[target.id]
        let rule = makeRule(
            id: target.id,
            scope: target.scope,
            layoutID: layoutID,
            layoutName: layoutName,
            context: context,
            existing: existing,
            now: now
        )
        rules[target.id] = rule

        var appFallbackID: String?
        if target.scope == .window, settings.applyAppFallback {
            let fallbackExisting = rules[context.appRuleID]
            let appRule = makeRule(
                id: context.appRuleID,
                scope: .app,
                layoutID: layoutID,
                layoutName: layoutName,
                context: context,
                existing: fallbackExisting,
                now: now
            )
            rules[context.appRuleID] = appRule
            appFallbackID = context.appRuleID
        }

        return RecordOutcome(rule: rule, created: existing == nil, updatedAppFallbackID: appFallbackID)
    }

    /// Change a rule's layout from the management UI.
    @discardableResult
    public mutating func setLayout(ruleID: String, layoutID: String, layoutName: String?, now: Date = Date()) -> StoredRule? {
        guard var rule = rules[ruleID] else { return nil }
        if rule.layoutID == layoutID {
            if let layoutName { rule.layoutName = layoutName }
        } else {
            rule.layoutID = layoutID
            rule.layoutName = layoutName
        }
        rule.updatedAt = now
        rules[ruleID] = rule
        return rule
    }

    public mutating func removeRule(id: String) {
        rules.removeValue(forKey: id)
    }

    public mutating func removeAllRules() {
        rules.removeAll()
    }

    public func rules(in scope: ContextScope) -> [StoredRule] {
        rules.values.filter { $0.scope == scope }
    }

    // MARK: - Building rules

    private func makeRule(
        id: String,
        scope: ContextScope,
        layoutID: String,
        layoutName: String?,
        context: FocusContext,
        existing: StoredRule?,
        now: Date
    ) -> StoredRule {
        let resolvedName: String?
        if let existing, existing.layoutID == layoutID {
            resolvedName = layoutName ?? existing.layoutName
        } else {
            resolvedName = layoutName
        }

        switch scope {
        case .web:
            let web = context.web
            return StoredRule(
                id: id,
                scope: .web,
                layoutID: layoutID,
                layoutName: resolvedName,
                displayName: web?.displayTitle ?? "Web page",
                detail: web?.canonicalURL ?? id,
                bundleIdentifier: nil,
                appName: nil,
                windowNumber: nil,
                windowTitle: nil,
                host: web?.host,
                route: web?.route,
                url: web?.rawURL,
                createdAt: existing?.createdAt ?? now,
                updatedAt: now
            )

        case .window:
            let title = context.windowTitle?.trimmingCharacters(in: .whitespacesAndNewlines)
            let display = (title?.isEmpty == false ? title! : "\(context.appName) window")
            let detail: String
            if let number = context.windowNumber {
                detail = "\(context.appName) · Window #\(number)"
            } else {
                detail = context.appName
            }
            return StoredRule(
                id: id,
                scope: .window,
                layoutID: layoutID,
                layoutName: resolvedName,
                displayName: display,
                detail: detail,
                bundleIdentifier: context.bundleIdentifier,
                appName: context.appName,
                windowNumber: context.windowNumber,
                windowTitle: title,
                createdAt: existing?.createdAt ?? now,
                updatedAt: now
            )

        case .app:
            return StoredRule(
                id: id,
                scope: .app,
                layoutID: layoutID,
                layoutName: resolvedName,
                displayName: context.appName,
                detail: context.bundleIdentifier,
                bundleIdentifier: context.bundleIdentifier,
                appName: context.appName,
                createdAt: existing?.createdAt ?? now,
                updatedAt: now
            )
        }
    }
}
