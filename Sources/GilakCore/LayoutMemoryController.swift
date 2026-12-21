import Foundation

// MARK: - Snapshots and outputs

public struct LayoutState: Equatable, Sendable {
    public var currentID: String?
    public var available: [InputSource]

    public init(currentID: String?, available: [InputSource]) {
        self.currentID = currentID
        self.available = available
    }

    public func source(id: String?) -> InputSource? {
        guard let id else { return nil }
        return available.first(where: { $0.id == id })
    }
}

public struct TickInput: Equatable, Sendable {
    /// `nil` means no managed context is focused (for example Gilak
    /// itself or a transient system UI). This suspends memory switching.
    public var context: FocusContext?
    public var layoutState: LayoutState
    public var now: Date

    public init(context: FocusContext?, layoutState: LayoutState, now: Date = Date()) {
        self.context = context
        self.layoutState = layoutState
        self.now = now
    }
}

public struct MemoryEvent: Equatable, Sendable {
    public enum Kind: String, Equatable, Sendable {
        case restored
        case learned
        case userChanged
        case unavailable
    }

    public var kind: Kind
    public var date: Date
    public var context: FocusContext
    public var layoutID: String
    public var layoutName: String
    public var ruleID: String?
    public var origin: RuleOrigin
    public var scope: ContextScope
    public var didSwitch: Bool

    public init(
        kind: Kind,
        date: Date,
        context: FocusContext,
        layoutID: String,
        layoutName: String,
        ruleID: String?,
        origin: RuleOrigin,
        scope: ContextScope,
        didSwitch: Bool
    ) {
        self.kind = kind
        self.date = date
        self.context = context
        self.layoutID = layoutID
        self.layoutName = layoutName
        self.ruleID = ruleID
        self.origin = origin
        self.scope = scope
        self.didSwitch = didSwitch
    }
}

public struct TickOutcome: Equatable, Sendable {
    public var events: [MemoryEvent]
    public var rulesChanged: Bool
    public var appliedLayoutID: String?

    public init(events: [MemoryEvent] = [], rulesChanged: Bool = false, appliedLayoutID: String? = nil) {
        self.events = events
        self.rulesChanged = rulesChanged
        self.appliedLayoutID = appliedLayoutID
    }

    public var isEmpty: Bool {
        events.isEmpty && !rulesChanged && appliedLayoutID == nil
    }

    mutating func merge(_ other: TickOutcome) {
        events.append(contentsOf: other.events)
        rulesChanged = rulesChanged || other.rulesChanged
        appliedLayoutID = other.appliedLayoutID ?? appliedLayoutID
    }
}

// MARK: - Controller

/// Pure state machine that turns context snapshots and layout snapshots into
/// layout selections and memory updates. All I/O is injected by the caller.
///
/// Lifecycle of a switch:
///   1. The context identity changes.
///   2. A saved rule is resolved, or the current layout is learned.
///   3. If the rule's layout differs, `applyLayout` is invoked and the
///      controller waits (briefly) for TIS to report the new source.
///   4. While that automatic switch is pending, input-source changes are not
///      mistaken for manual user changes.
public final class LayoutMemoryController {
    public var engine: LayoutMemoryEngine
    public var settings: AppSettings

    /// The currently managed external context. `nil` while Gilak itself
    /// (or a transient system UI) is focused.
    public private(set) var activeContext: FocusContext?
    /// The last managed external context, retained for display.
    public private(set) var lastSeenContext: FocusContext?

    public private(set) var observedSourceID: String?
    public private(set) var pendingAppliedSourceID: String?
    public private(set) var pendingPreviousSourceID: String?
    public private(set) var pendingDeadline: Date?

    /// After an automatic switch lands, hold the target briefly so a late
    /// macOS "automatic input source" switch cannot be mistaken for a manual
    /// change and overwrite the saved rule.
    public private(set) var guardSourceID: String?
    public private(set) var guardDeadline: Date?

    public private(set) var activeRuleID: String?
    public private(set) var activeRuleOrigin: RuleOrigin = .none
    public private(set) var activeScope: ContextScope?

    public let applyTimeout: TimeInterval
    public let guardDuration: TimeInterval

    public init(
        rules: [String: StoredRule] = [:],
        settings: AppSettings = AppSettings(),
        applyTimeout: TimeInterval = 1.2,
        guardDuration: TimeInterval = 0.3
    ) {
        self.engine = LayoutMemoryEngine(rules: rules)
        self.settings = settings
        self.applyTimeout = applyTimeout
        self.guardDuration = guardDuration
    }

    // MARK: Polling tick

    public func tick(input: TickInput, applyLayout: (String) -> Bool) -> TickOutcome {
        var outcome = TickOutcome()
        guard let currentID = input.layoutState.currentID else { return outcome }

        guard let context = input.context else {
            // Gilak or transient system UI is frontmost. Suspend memory
            // without clearing the last context shown in the UI.
            clearTransientState()
            observedSourceID = currentID
            activeContext = nil
            activeRuleID = nil
            activeRuleOrigin = .none
            activeScope = nil
            return outcome
        }

        let isNewContext = activeContext?.identityKey != context.identityKey
        if isNewContext {
            activeContext = context
            lastSeenContext = context
            clearTransientState()
            observedSourceID = currentID
            activeRuleID = nil
            activeRuleOrigin = .none
            activeScope = nil

            guard settings.isEnabled else { return outcome }
            return enterContext(
                context,
                currentID: currentID,
                now: input.now,
                layoutState: input.layoutState,
                applyLayout: applyLayout
            )
        }

        // Same context: reconcile an automatic switch first.
        if let pending = pendingAppliedSourceID {
            if currentID == pending {
                pendingAppliedSourceID = nil
                pendingPreviousSourceID = nil
                pendingDeadline = nil
                observedSourceID = currentID
                guardSourceID = pending
                guardDeadline = input.now.addingTimeInterval(guardDuration)
                return outcome
            }

            // The user picked a third layout while the automatic switch was
            // still in flight. Treat that as a manual change immediately.
            if currentID != pendingPreviousSourceID {
                pendingAppliedSourceID = nil
                pendingPreviousSourceID = nil
                pendingDeadline = nil
                observedSourceID = currentID
                guardSourceID = nil
                guardDeadline = nil
                guard settings.isEnabled else {
                    activeRuleID = nil
                    activeRuleOrigin = .none
                    activeScope = nil
                    return outcome
                }
                return recordManualChange(
                    to: currentID,
                    context: context,
                    now: input.now,
                    layoutState: input.layoutState
                )
            }

            if let deadline = pendingDeadline, input.now < deadline {
                // TIS has not reported the new source yet. Keep waiting.
                observedSourceID = currentID
                return outcome
            }

            // The automatic switch did not take effect in time. Resynchronize
            // without recording a spurious manual change.
            pendingAppliedSourceID = nil
            pendingPreviousSourceID = nil
            pendingDeadline = nil
            observedSourceID = currentID
            return outcome
        }

        // Shortly after an automatic switch, re-assert the target if macOS's
        // own per-document input switching overrides it. Do not record this
        // as a manual change.
        if let guardSource = guardSourceID {
            if let deadline = guardDeadline, input.now < deadline {
                if currentID != guardSource {
                    if settings.isEnabled,
                       input.layoutState.source(id: guardSource) != nil,
                       applyLayout(guardSource) {
                        observedSourceID = currentID
                        pendingAppliedSourceID = guardSource
                        pendingPreviousSourceID = currentID
                        pendingDeadline = input.now.addingTimeInterval(applyTimeout)
                        outcome.appliedLayoutID = guardSource
                    } else {
                        guardSourceID = nil
                        guardDeadline = nil
                        observedSourceID = currentID
                    }
                } else {
                    observedSourceID = currentID
                }
                return outcome
            } else {
                guardSourceID = nil
                guardDeadline = nil
            }
        }

        guard let observed = observedSourceID else {
            observedSourceID = currentID
            return outcome
        }

        if currentID != observed {
            observedSourceID = currentID
            guard settings.isEnabled else {
                activeRuleID = nil
                activeRuleOrigin = .none
                activeScope = nil
                return outcome
            }
            outcome = recordManualChange(
                to: currentID,
                context: context,
                now: input.now,
                layoutState: input.layoutState
            )
        }

        return outcome
    }

    // MARK: Re-evaluation

    /// Re-apply memory after settings or rules change. Uses the supplied
    /// external context; when `nil` (Gilak is focused), only pending
    /// runtime state is cleared and nothing is applied.
    public func reevaluate(input: TickInput, applyLayout: (String) -> Bool) -> TickOutcome {
        clearTransientState()

        guard let currentID = input.layoutState.currentID else { return TickOutcome() }
        observedSourceID = currentID

        guard let context = input.context else {
            activeContext = nil
            activeRuleID = nil
            activeRuleOrigin = .none
            activeScope = nil
            return TickOutcome()
        }

        activeContext = context
        lastSeenContext = context

        guard settings.isEnabled else {
            activeRuleID = nil
            activeRuleOrigin = .none
            activeScope = nil
            return TickOutcome()
        }

        return enterContext(
            context,
            currentID: currentID,
            now: input.now,
            layoutState: input.layoutState,
            applyLayout: applyLayout
        )
    }

    // MARK: Rule management

    @discardableResult
    public func setRuleLayout(ruleID: String, layoutID: String, layoutName: String?, now: Date = Date()) -> StoredRule? {
        engine.setLayout(ruleID: ruleID, layoutID: layoutID, layoutName: layoutName, now: now)
    }

    public func deleteRule(id: String) {
        engine.removeRule(id: id)
        if activeRuleID == id {
            activeRuleID = nil
            activeRuleOrigin = .none
            activeScope = nil
        }
    }

    public func removeAllRules() {
        engine.removeAllRules()
        activeRuleID = nil
        activeRuleOrigin = .none
        activeScope = nil
        clearTransientState()
    }

    private func clearTransientState() {
        pendingAppliedSourceID = nil
        pendingPreviousSourceID = nil
        pendingDeadline = nil
        guardSourceID = nil
        guardDeadline = nil
    }

    // MARK: Entering a context

    private func enterContext(
        _ context: FocusContext,
        currentID: String,
        now: Date,
        layoutState: LayoutState,
        applyLayout: (String) -> Bool
    ) -> TickOutcome {
        var outcome = TickOutcome()

        if let resolution = engine.resolution(for: context, settings: settings) {
            let rule = resolution.rule
            activeRuleID = rule.id
            activeRuleOrigin = resolution.origin
            activeScope = rule.scope

            let layout = layoutState.source(id: rule.layoutID)
            let name = layout?.name ?? rule.layoutName ?? rule.layoutID

            guard layout != nil else {
                outcome.events.append(
                    MemoryEvent(
                        kind: .unavailable,
                        date: now,
                        context: context,
                        layoutID: rule.layoutID,
                        layoutName: name,
                        ruleID: rule.id,
                        origin: resolution.origin,
                        scope: rule.scope,
                        didSwitch: false
                    )
                )
                return outcome
            }

            if rule.layoutID == currentID {
                outcome.events.append(
                    MemoryEvent(
                        kind: .restored,
                        date: now,
                        context: context,
                        layoutID: rule.layoutID,
                        layoutName: name,
                        ruleID: rule.id,
                        origin: resolution.origin,
                        scope: rule.scope,
                        didSwitch: false
                    )
                )
                return outcome
            }

            if applyLayout(rule.layoutID) {
                pendingAppliedSourceID = rule.layoutID
                pendingPreviousSourceID = currentID
                pendingDeadline = now.addingTimeInterval(applyTimeout)
                outcome.appliedLayoutID = rule.layoutID
                outcome.events.append(
                    MemoryEvent(
                        kind: .restored,
                        date: now,
                        context: context,
                        layoutID: rule.layoutID,
                        layoutName: name,
                        ruleID: rule.id,
                        origin: resolution.origin,
                        scope: rule.scope,
                        didSwitch: true
                    )
                )
            } else {
                outcome.events.append(
                    MemoryEvent(
                        kind: .unavailable,
                        date: now,
                        context: context,
                        layoutID: rule.layoutID,
                        layoutName: name,
                        ruleID: rule.id,
                        origin: resolution.origin,
                        scope: rule.scope,
                        didSwitch: false
                    )
                )
            }
            return outcome
        }

        // No rule yet: learn the layout that is currently active.
        guard let currentLayout = layoutState.source(id: currentID) else {
            return outcome
        }
        let recorded = engine.record(
            layoutID: currentID,
            layoutName: currentLayout.name,
            for: context,
            now: now,
            settings: settings
        )
        outcome.rulesChanged = true
        activeRuleID = recorded.rule.id
        activeRuleOrigin = .learned
        activeScope = recorded.rule.scope
        outcome.events.append(
            MemoryEvent(
                kind: .learned,
                date: now,
                context: context,
                layoutID: currentID,
                layoutName: currentLayout.name,
                ruleID: recorded.rule.id,
                origin: .learned,
                scope: recorded.rule.scope,
                didSwitch: false
            )
        )
        return outcome
    }

    private func recordManualChange(
        to layoutID: String,
        context: FocusContext,
        now: Date,
        layoutState: LayoutState
    ) -> TickOutcome {
        var outcome = TickOutcome()
        guardSourceID = nil
        guardDeadline = nil
        let name = layoutState.source(id: layoutID)?.name ?? layoutID
        let recorded = engine.record(
            layoutID: layoutID,
            layoutName: name,
            for: context,
            now: now,
            settings: settings
        )
        outcome.rulesChanged = true
        activeRuleID = recorded.rule.id
        activeRuleOrigin = .manual
        activeScope = recorded.rule.scope
        outcome.events.append(
            MemoryEvent(
                kind: .userChanged,
                date: now,
                context: context,
                layoutID: layoutID,
                layoutName: name,
                ruleID: recorded.rule.id,
                origin: .manual,
                scope: recorded.rule.scope,
                didSwitch: false
            )
        )
        return outcome
    }
}
