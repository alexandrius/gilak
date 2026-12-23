import AppKit
import ApplicationServices
import Combine
import Foundation
import GilakCore

enum SidebarSection: String, CaseIterable, Identifiable {
    case dashboard
    case rules
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dashboard: return "Overview"
        case .rules: return "Layout Rules"
        case .settings: return "Settings"
        }
    }

    var systemImage: String {
        switch self {
        case .dashboard: return "square.grid.2x2"
        case .rules: return "keyboard"
        case .settings: return "gearshape"
        }
    }
}

/// Owns the system services, the pure memory controller, persisted rules, and
/// everything the SwiftUI views observe. No usage history is recorded.
@MainActor
final class AppCoordinator: ObservableObject {
    // MARK: Published state

    @Published private(set) var rules: [String: StoredRule]
    @Published private(set) var availableLayouts: [InputSource]
    @Published private(set) var currentSource: InputSource?
    /// The active context, or the last active context while Gilak itself is focused.
    @Published private(set) var activeContext: FocusContext?
    @Published private(set) var contextIsSuspended: Bool
    @Published private(set) var activeRuleID: String?
    @Published private(set) var activeRuleOrigin: RuleOrigin
    @Published private(set) var activeScope: ContextScope?
    @Published private(set) var accessibilityGranted: Bool
    @Published private(set) var isStarted = false
    @Published private(set) var launchAtLoginEnabled: Bool
    @Published private(set) var updateStatus: UpdateStatus = .idle
    @Published var launchAtLoginMessage: String?
    @Published private(set) var persistenceError: String?

    @Published var settings: AppSettings {
        didSet {
            guard oldValue != settings else { return }
            handleSettingsChange(from: oldValue)
        }
    }

    @Published var selectedSection: SidebarSection = .dashboard {
        didSet { updateDockVisibility() }
    }
    @Published var selectedRulesScope: ContextScope = .web

    // MARK: Private state

    private let layoutService: KeyboardLayoutService
    private let contextProvider: SystemContextProvider
    private let persistence: StatePersistence
    private let defaults: UserDefaults
    private let permissionSetupPanel = PermissionSetupPanel()
    private let updateChecker = GitHubUpdateChecker()
    private let dockPolicy = SettingsDockVisibility.Policy()
    private weak var mainWindow: NSWindow?
    private var controller: LayoutMemoryController
    private var pollTask: Task<Void, Never>?
    private let contextQueue = DispatchQueue(label: "com.alex.gilak.context", qos: .userInitiated)
    private var contextQueryInFlight = false
    private var followUpTickRequested = false
    private var workspaceObservers: [NSObjectProtocol] = []
    private var distributedObservers: [NSObjectProtocol] = []
    private var lastTickAt = Date.distantPast
    private var lastLayoutRefresh = Date.distantPast

    func setMainWindow(_ window: NSWindow?) {
        mainWindow = window
        updateDockVisibility()
    }

    private func updateDockVisibility() {
        dockPolicy.update(for: mainWindow, showingSettings: selectedSection == .settings)
    }

    var appVersion: String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }

    func checkForUpdates() {
        guard updateStatus != .checking else { return }
        guard let appVersion else {
            updateStatus = .failed
            return
        }
        updateStatus = .checking

        let checker = updateChecker
        Task { [weak self] in
            do {
                let update = try await checker.newerRelease(than: appVersion)
                self?.updateStatus = update.map { .available($0) } ?? .upToDate
            } catch {
                self?.updateStatus = .failed
            }
        }
    }

    // MARK: Init

    init(
        layoutService: KeyboardLayoutService? = nil,
        contextProvider: SystemContextProvider? = nil,
        persistence: StatePersistence = .default,
        defaults: UserDefaults = .standard
    ) {
        let resolvedLayoutService = layoutService ?? KeyboardLayoutService()
        let resolvedContextProvider = contextProvider ?? SystemContextProvider()
        let initialSources = resolvedLayoutService.availableSources()
        let initialSource = resolvedLayoutService.currentSource()

        self.layoutService = resolvedLayoutService
        self.contextProvider = resolvedContextProvider
        self.persistence = persistence
        self.defaults = defaults

        let loadedSettings = SettingsStore.load(from: defaults)
        let persisted = persistence.load()

        self.settings = loadedSettings
        self.controller = LayoutMemoryController(rules: persisted.rules, settings: loadedSettings)
        self.rules = persisted.rules
        self.availableLayouts = initialSources
        self.currentSource = initialSource
        self.activeContext = nil
        self.contextIsSuspended = false
        self.activeRuleID = nil
        self.activeRuleOrigin = .none
        self.activeScope = nil
        self.accessibilityGranted = AXIsProcessTrusted()
        self.launchAtLoginEnabled = LaunchAtLoginManager.isEnabled
        self.launchAtLoginMessage = LaunchAtLoginManager.requiresApproval
            ? "Approve Gilak in System Settings › General › Login Items."
            : nil
    }

    // MARK: Lifecycle

    func start() {
        guard !isStarted else { return }
        isStarted = true
        observeNotifications()
        refreshLayouts()
        if let source = layoutService.currentSource() {
            updateCurrentSource(source)
        }

        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { break }
                self.tick()
                let interval = max(0.2, self.settings.clampedPollInterval)
                try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
            }
        }
    }

    private func observeNotifications() {
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let activationToken = workspaceCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick(force: true)
            }
        }
        workspaceObservers.append(activationToken)

        let distributedCenter = DistributedNotificationCenter.default()
        let sourceToken = distributedCenter.addObserver(
            forName: KeyboardLayoutService.selectedSourceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.tick(force: true)
            }
        }
        distributedObservers.append(sourceToken)
    }

    private func refreshLayouts(now: Date = Date()) {
        let latest = layoutService.availableSources()
        if availableLayouts != latest {
            availableLayouts = latest
        }
        lastLayoutRefresh = now
    }

    private func updateCurrentSource(_ source: InputSource?) {
        guard let source else { return }
        if currentSource != source {
            currentSource = source
        }
    }

    // MARK: Polling

    func tick(force: Bool = false) {
        guard isStarted else { return }
        let now = Date()
        if !force, now.timeIntervalSince(lastTickAt) < 0.025 { return }
        lastTickAt = now
        updateDockVisibility()

        if now.timeIntervalSince(lastLayoutRefresh) >= 5 {
            refreshLayouts(now: now)
        }

        let granted = AXIsProcessTrusted()
        if granted != accessibilityGranted {
            accessibilityGranted = granted
            if granted && !PermissionGuidance.usesScopedOverrideFlow {
                permissionSetupPanel.close()
            }
        }

        guard let source = layoutService.currentSource() else { return }
        updateCurrentSource(source)

        // Never run Accessibility tree walks on the main thread. If a query is
        // already running, remember forced ticks and coalesce them.
        if contextQueryInFlight {
            if force { followUpTickRequested = true }
            return
        }
        contextQueryInFlight = true

        let snapshot = contextProvider.frontmostSnapshot()
        let provider = contextProvider
        let sourceID = source.id

        contextQueue.async { [weak self, provider, snapshot, sourceID] in
            let context = snapshot.flatMap { provider.context(for: $0) }
            DispatchQueue.main.async { [weak self] in
                self?.finishTick(context: context, fallbackSourceID: sourceID)
            }
        }
    }

    private func finishTick(context: FocusContext?, fallbackSourceID: String) {
        contextQueryInFlight = false

        // Read the real input source at completion time: it may have changed
        // while the AX query was running.
        let actual = layoutService.currentSource()
        let currentID = actual?.id ?? fallbackSourceID
        updateCurrentSource(actual)

        let input = TickInput(
            context: context,
            layoutState: LayoutState(currentID: currentID, available: availableLayouts),
            now: Date()
        )
        let outcome = controller.tick(input: input) { [weak self] id in
            self?.layoutService.select(id: id) ?? false
        }
        updateCurrentSource(layoutService.currentSource())
        apply(outcome)

        if followUpTickRequested {
            followUpTickRequested = false
            tick(force: true)
        }
    }

    private func reevaluateNow() {
        guard isStarted else { return }
        refreshLayouts()
        guard let source = layoutService.currentSource() else { return }
        updateCurrentSource(source)

        // Use the controller's externally active context. When no managed
        // context is active nothing is applied until a normal app is focused.
        let input = TickInput(
            context: controller.activeContext,
            layoutState: LayoutState(currentID: source.id, available: availableLayouts),
            now: Date()
        )
        let outcome = controller.reevaluate(input: input) { [weak self] id in
            self?.layoutService.select(id: id) ?? false
        }
        updateCurrentSource(layoutService.currentSource())
        apply(outcome)
    }

    private func apply(_ outcome: TickOutcome) {
        let newRules = controller.engine.rules
        if rules != newRules {
            rules = newRules
        }

        let newActiveContext = controller.activeContext ?? controller.lastSeenContext
        if activeContext != newActiveContext {
            activeContext = newActiveContext
        }

        let suspended = controller.activeContext == nil && controller.lastSeenContext != nil
        if contextIsSuspended != suspended {
            contextIsSuspended = suspended
        }

        if activeRuleID != controller.activeRuleID {
            activeRuleID = controller.activeRuleID
        }
        if activeRuleOrigin != controller.activeRuleOrigin {
            activeRuleOrigin = controller.activeRuleOrigin
        }
        if activeScope != controller.activeScope {
            activeScope = controller.activeScope
        }

        if outcome.rulesChanged {
            persistState()
        }
    }

    // MARK: Settings

    private func handleSettingsChange(from old: AppSettings) {
        SettingsStore.save(settings, to: defaults)
        controller.settings = settings
        guard isStarted else { return }

        let enabledChanged = old.isEnabled != settings.isEnabled
        let memoryPolicyChanged = old.rememberWebContexts != settings.rememberWebContexts
            || old.rememberPerWindow != settings.rememberPerWindow
            || old.applyAppFallback != settings.applyAppFallback

        if enabledChanged || memoryPolicyChanged {
            reevaluateNow()
        }
    }

    // MARK: Rule management

    func setRuleLayout(ruleID: String, layoutID: String) {
        let layoutName = availableLayouts.first(where: { $0.id == layoutID })?.name
        guard let updated = controller.setRuleLayout(
            ruleID: ruleID,
            layoutID: layoutID,
            layoutName: layoutName,
            now: Date()
        ) else { return }

        rules = controller.engine.rules
        let effectiveForActive: Bool = {
            guard let context = controller.activeContext else { return false }
            return controller.engine.resolution(for: context, settings: settings)?.rule.id == ruleID
        }()

        if effectiveForActive {
            reevaluateNow()
        } else {
            persistState()
        }
        _ = updated
    }

    func deleteRule(id: String) {
        guard controller.engine.rules[id] != nil else { return }
        controller.deleteRule(id: id)
        rules = controller.engine.rules
        if activeRuleID != controller.activeRuleID {
            activeRuleID = controller.activeRuleID
        }
        if activeRuleOrigin != controller.activeRuleOrigin {
            activeRuleOrigin = controller.activeRuleOrigin
        }
        if activeScope != controller.activeScope {
            activeScope = controller.activeScope
        }
        persistState()
    }

    func resetAllData() {
        controller.removeAllRules()
        rules = [:]
        activeRuleID = nil
        activeRuleOrigin = .none
        activeScope = nil
        persistState()
    }

    func revealDataFolder() {
        let directory = persistence.fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if FileManager.default.fileExists(atPath: persistence.fileURL.path) {
            NSWorkspace.shared.activateFileViewerSelecting([persistence.fileURL])
        } else {
            NSWorkspace.shared.open(directory)
        }
    }

    // MARK: Permissions

    func requestAccessibility() {
        let needsAccess = !AXIsProcessTrusted()
        if needsAccess {
            let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            _ = AXIsProcessTrustedWithOptions(options)
        }
        // Give System Settings time to put its window on screen before placing the guide.
        Task { @MainActor [weak self] in
            if needsAccess { try? await Task.sleep(for: .milliseconds(350)) }
            self?.openAccessibilitySettings()
            try? await Task.sleep(for: .milliseconds(450))
            self?.permissionSetupPanel.show { [weak self] in self?.openAccessibilitySettings() }
            for delay in [1.0, 2.5, 5.0] {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard let self else { break }
                self.tick(force: true)
            }
        }
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try LaunchAtLoginManager.setEnabled(enabled)
            launchAtLoginEnabled = LaunchAtLoginManager.isEnabled
            if enabled && LaunchAtLoginManager.requiresApproval {
                launchAtLoginMessage = "Approve Gilak in System Settings › General › Login Items."
            } else {
                launchAtLoginMessage = nil
            }
        } catch {
            launchAtLoginEnabled = LaunchAtLoginManager.isEnabled
            launchAtLoginMessage = "Could not update login item: \(error.localizedDescription)"
        }
    }

    private func persistState() {
        do {
            try persistence.save(PersistedState(rules: rules))
            if persistenceError != nil {
                persistenceError = nil
            }
        } catch {
            let message = error.localizedDescription
            if persistenceError != message {
                persistenceError = message
            }
        }
    }

    // MARK: Derived UI state

    var dataFileURL: URL {
        persistence.fileURL
    }

    var currentRule: StoredRule? {
        guard let id = activeRuleID else { return nil }
        return rules[id]
    }

    var isActiveRuleUnavailable: Bool {
        guard let currentRule, activeRuleOrigin != .none else { return false }
        return !availableLayouts.contains(where: { $0.id == currentRule.layoutID })
    }

    func layoutSource(for rule: StoredRule) -> InputSource? {
        availableLayouts.first(where: { $0.id == rule.layoutID })
    }

    var menuBarTitle: String {
        if !settings.isEnabled { return "Paused" }
        let code = currentSource?.shortCode ?? "—"
        if let activeContext {
            let name = activeContext.compactName
            let shortName = name.count > 12 ? String(name.prefix(11)) + "…" : name
            return "\(code) · \(shortName)"
        }
        return code
    }

    var menuBarLayoutCode: String {
        currentSource?.shortCode ?? "—"
    }

    func rules(in scope: ContextScope) -> [StoredRule] {
        rules.values
            .filter { $0.scope == scope }
            .sorted { $0.updatedAt > $1.updatedAt }
    }
}
