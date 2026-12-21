import XCTest
@testable import GilakCore

final class LayoutMemoryControllerTests: XCTestCase {
    private let us = InputSource(id: "com.apple.keylayout.US", name: "U.S.", languages: ["en"])
    private let ge = InputSource(id: "com.apple.keylayout.Georgian-QWERTY", name: "Georgian – QWERTY", languages: ["ka"])
    private let ru = InputSource(id: "com.apple.keylayout.Russian-Phonetic", name: "Russian – Phonetic", languages: ["ru"])

    private final class FakeLayouts {
        var currentID: String?
        let available: [InputSource]
        var nextApplySucceeds = true
        var deferSwitch = false
        private(set) var appliedIDs: [String] = []

        init(currentID: String?, available: [InputSource]) {
            self.currentID = currentID
            self.available = available
        }

        var state: LayoutState {
            LayoutState(currentID: currentID, available: available)
        }

        func select(_ id: String) -> Bool {
            appliedIDs.append(id)
            let succeeds = nextApplySucceeds
            nextApplySucceeds = true
            guard succeeds, available.contains(where: { $0.id == id }) else { return false }
            if !deferSwitch {
                currentID = id
            }
            return true
        }
    }

    private func makeFake(current: InputSource? = nil) -> FakeLayouts {
        FakeLayouts(currentID: (current ?? us).id, available: [us, ge, ru])
    }

    private func tick(_ controller: LayoutMemoryController, _ fake: FakeLayouts, _ context: FocusContext?, at time: TimeInterval) -> TickOutcome {
        controller.tick(
            input: TickInput(context: context, layoutState: fake.state, now: Date(timeIntervalSince1970: time)),
            applyLayout: fake.select
        )
    }

    private func reevaluate(_ controller: LayoutMemoryController, _ fake: FakeLayouts, _ context: FocusContext?, at time: TimeInterval) -> TickOutcome {
        controller.reevaluate(
            input: TickInput(context: context, layoutState: fake.state, now: Date(timeIntervalSince1970: time)),
            applyLayout: fake.select
        )
    }

    private func telegramChat(
        _ chat: String,
        window: UInt32 = 7,
        bundle: String = "com.google.Chrome",
        app: String = "Google Chrome"
    ) -> FocusContext {
        let url = URL(string: "https://web.telegram.org/a/#\(chat)")!
        return FocusContext(
            bundleIdentifier: bundle,
            appName: app,
            pid: 100,
            windowNumber: window,
            windowTitle: "Telegram Web",
            web: WebContextParser.parse(url),
            capturedAt: Date(timeIntervalSince1970: 0)
        )
    }

    private func native(_ app: String, bundle: String, window: UInt32, title: String? = nil) -> FocusContext {
        FocusContext(
            bundleIdentifier: bundle,
            appName: app,
            pid: 200,
            windowNumber: window,
            windowTitle: title ?? "\(app) window",
            web: nil,
            capturedAt: Date(timeIntervalSince1970: 0)
        )
    }

    // MARK: The Telegram chat scenario

    func testTelegramChatsRememberIndependentLayoutsAndSwitchAutomatically() {
        let controller = LayoutMemoryController(applyTimeout: 1.0)
        let fake = makeFake(current: us)
        let chatA = telegramChat("111")
        let chatB = telegramChat("222")
        let chatC = telegramChat("333")

        // First visit to chat A learns the current layout.
        var out = tick(controller, fake, chatA, at: 1)
        XCTAssertEqual(out.events.map(\.kind), [.learned])
        XCTAssertEqual(out.events.first?.layoutID, us.id)
        XCTAssertEqual(out.events.first?.scope, .web)
        XCTAssertEqual(controller.activeRuleOrigin, .learned)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, us.id)
        XCTAssertTrue(fake.appliedIDs.isEmpty)
        XCTAssertEqual(fake.currentID, us.id)

        // User switches to Georgian in chat A.
        fake.currentID = ge.id
        out = tick(controller, fake, chatA, at: 2)
        XCTAssertEqual(out.events.map(\.kind), [.userChanged])
        XCTAssertEqual(out.events.first?.layoutID, ge.id)
        XCTAssertEqual(controller.activeRuleOrigin, .manual)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ge.id)
        XCTAssertEqual(controller.engine.rules.count, 1, "A web change must not create window or app rules")

        // Chat B first inherits the current layout (Georgian) and remembers it.
        out = tick(controller, fake, chatB, at: 3)
        XCTAssertEqual(out.events.map(\.kind), [.learned])
        XCTAssertEqual(out.events.first?.layoutID, ge.id)
        XCTAssertEqual(controller.engine.rules[chatB.webRuleID!]?.layoutID, ge.id)

        // User switches to Russian in chat B.
        fake.currentID = ru.id
        out = tick(controller, fake, chatB, at: 4)
        XCTAssertEqual(out.events.map(\.kind), [.userChanged])
        XCTAssertEqual(controller.engine.rules[chatB.webRuleID!]?.layoutID, ru.id)

        // Switching back to chat A restores Georgian.
        out = tick(controller, fake, chatA, at: 5)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.layoutID, ge.id)
        XCTAssertEqual(out.events.first?.origin, .web)
        XCTAssertEqual(out.events.first?.didSwitch, true)
        XCTAssertEqual(out.appliedLayoutID, ge.id)
        XCTAssertEqual(fake.currentID, ge.id)
        XCTAssertEqual(controller.pendingAppliedSourceID, ge.id)

        // The next tick observes the automatic switch and does not record it as manual.
        out = tick(controller, fake, chatA, at: 6)
        XCTAssertTrue(out.isEmpty)
        XCTAssertNil(controller.pendingAppliedSourceID)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ge.id)

        // Switching to chat B restores Russian.
        out = tick(controller, fake, chatB, at: 7)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.layoutID, ru.id)
        XCTAssertEqual(fake.currentID, ru.id)
        XCTAssertTrue(tick(controller, fake, chatB, at: 8).isEmpty)

        // Unseen chat C inherits current layout and is tracked independently.
        out = tick(controller, fake, chatC, at: 9)
        XCTAssertEqual(out.events.map(\.kind), [.learned])
        XCTAssertEqual(out.events.first?.layoutID, ru.id)
        XCTAssertEqual(controller.engine.rules[chatC.webRuleID!]?.layoutID, ru.id)

        // A's and B's rules remain untouched.
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ge.id)
        XCTAssertEqual(controller.engine.rules[chatB.webRuleID!]?.layoutID, ru.id)
        XCTAssertEqual(controller.engine.rules.count, 3)
    }

    func testTelegramChatRuleIsSharedWithInstalledChromePWA() {
        let chromeChat = telegramChat("777", window: 7)
        let pwaChat = telegramChat(
            "777",
            window: 1,
            bundle: "com.google.Chrome.app.majioicmcnmdhhlgmkahaleckhjbmlk",
            app: "Telegram Web"
        )
        XCTAssertNotEqual(chromeChat.identityKey, pwaChat.identityKey)
        XCTAssertEqual(chromeChat.webRuleID, pwaChat.webRuleID)

        let controller = LayoutMemoryController(applyTimeout: 1.0)
        let fake = makeFake(current: us)

        // Learn US in Chrome, then switch to Georgian there.
        _ = tick(controller, fake, chromeChat, at: 1)
        fake.currentID = ge.id
        _ = tick(controller, fake, chromeChat, at: 2)
        XCTAssertEqual(controller.engine.rules[chromeChat.webRuleID!]?.layoutID, ge.id)

        // Later the layout is Russian (for example changed while Gilak was
        // focused), then the installed Telegram Web PWA window is focused.
        // The shared web chat rule restores Georgian without a PWA-specific rule.
        fake.currentID = ru.id
        let out = tick(controller, fake, pwaChat, at: 5)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.origin, .web)
        XCTAssertEqual(out.events.first?.layoutID, ge.id)
        XCTAssertEqual(out.events.first?.didSwitch, true)
        XCTAssertEqual(fake.currentID, ge.id)
        XCTAssertEqual(controller.engine.rules.count, 1)
        XCTAssertNil(controller.engine.rules[pwaChat.appRuleID])
        XCTAssertNil(controller.engine.rules[pwaChat.windowRuleID!])
        XCTAssertTrue(tick(controller, fake, pwaChat, at: 6).isEmpty)
    }

    // MARK: Chrome tabs

    func testChromeTabsRememberLayoutsByURLIncludingNewTab() throws {
        let newTabWeb = try XCTUnwrap(WebContextParser.parse("chrome://newtab/"))
        let exampleWeb = try XCTUnwrap(WebContextParser.parse("https://example.com/"))
        let otherWeb = try XCTUnwrap(WebContextParser.parse("https://example.org/"))

        func chromeTab(_ web: WebContext, title: String) -> FocusContext {
            FocusContext(
                bundleIdentifier: "com.google.Chrome",
                appName: "Google Chrome",
                pid: 100,
                windowNumber: 57,
                windowTitle: title,
                web: web,
                capturedAt: Date(timeIntervalSince1970: 0)
            )
        }

        let newTab = chromeTab(newTabWeb, title: "New Tab - Google Chrome")
        let example = chromeTab(exampleWeb, title: "Example Domain - Google Chrome")
        let other = chromeTab(otherWeb, title: "Example Domain - Google Chrome")

        let controller = LayoutMemoryController(applyTimeout: 1.0)
        let fake = makeFake(current: us)

        // New Tab is learned as its own web context, not as a Chrome window rule.
        var out = tick(controller, fake, newTab, at: 1)
        XCTAssertEqual(out.events.map(\.kind), [.learned])
        XCTAssertEqual(out.events.first?.scope, .web)
        XCTAssertEqual(controller.engine.rules[newTabWeb.ruleID]?.layoutID, us.id)
        XCTAssertNil(controller.engine.rules[newTab.windowRuleID!])

        fake.currentID = ge.id
        out = tick(controller, fake, newTab, at: 2)
        XCTAssertEqual(out.events.map(\.kind), [.userChanged])
        XCTAssertEqual(controller.engine.rules[newTabWeb.ruleID]?.layoutID, ge.id)
        XCTAssertNil(controller.engine.rules["app|com.google.Chrome"])

        // Switching tabs to example.com creates a distinct URL rule.
        out = tick(controller, fake, example, at: 3)
        XCTAssertEqual(out.events.map(\.kind), [.learned])
        XCTAssertEqual(out.events.first?.scope, .web)
        XCTAssertEqual(controller.engine.rules[exampleWeb.ruleID]?.layoutID, ge.id)
        fake.currentID = ru.id
        out = tick(controller, fake, example, at: 4)
        XCTAssertEqual(out.events.map(\.kind), [.userChanged])
        XCTAssertEqual(controller.engine.rules[exampleWeb.ruleID]?.layoutID, ru.id)

        // Two tabs with the same window title but different URLs are still distinct.
        out = tick(controller, fake, other, at: 5)
        XCTAssertEqual(out.events.map(\.kind), [.learned])
        XCTAssertEqual(controller.engine.rules[otherWeb.ruleID]?.layoutID, ru.id)
        XCTAssertEqual(controller.engine.rules.count, 3)
        XCTAssertNil(controller.engine.rules[newTab.windowRuleID!])

        // New Tab → Georgian restored.
        out = tick(controller, fake, newTab, at: 6)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.origin, .web)
        XCTAssertEqual(out.events.first?.layoutID, ge.id)
        XCTAssertEqual(fake.currentID, ge.id)
        XCTAssertTrue(tick(controller, fake, newTab, at: 7).isEmpty)

        // example.com → Russian restored.
        out = tick(controller, fake, example, at: 8)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.origin, .web)
        XCTAssertEqual(out.events.first?.layoutID, ru.id)
        XCTAssertEqual(fake.currentID, ru.id)
        XCTAssertTrue(tick(controller, fake, example, at: 9).isEmpty)

        // example.org already matches Russian but still resolves via its web rule.
        out = tick(controller, fake, other, at: 10)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.origin, .web)
        XCTAssertEqual(out.events.first?.didSwitch, false)
        XCTAssertEqual(controller.engine.rules.count, 3)
    }

    // MARK: Native windows and app fallback

    func testTerminalAndFinderWindowsRestoreTheirOwnLayouts() {
        let controller = LayoutMemoryController(applyTimeout: 1.0)
        let fake = makeFake(current: us)
        let terminal1 = native("Terminal", bundle: "com.apple.Terminal", window: 101, title: "zsh — project")
        let finder1 = native("Finder", bundle: "com.apple.finder", window: 201, title: "Documents")

        // Terminal starts with English and is learned for this window and the app fallback.
        var out = tick(controller, fake, terminal1, at: 1)
        XCTAssertEqual(out.events.map(\.kind), [.learned])
        XCTAssertEqual(out.events.first?.scope, .window)
        XCTAssertEqual(controller.engine.rules[terminal1.windowRuleID!]?.layoutID, us.id)
        XCTAssertEqual(controller.engine.rules["app|com.apple.Terminal"]?.layoutID, us.id)

        // Finder first opens with the carried-over English layout.
        out = tick(controller, fake, finder1, at: 2)
        XCTAssertEqual(out.events.map(\.kind), [.learned])
        XCTAssertEqual(out.events.first?.layoutID, us.id)

        // User sets Russian in Finder.
        fake.currentID = ru.id
        out = tick(controller, fake, finder1, at: 3)
        XCTAssertEqual(out.events.map(\.kind), [.userChanged])
        XCTAssertEqual(controller.engine.rules[finder1.windowRuleID!]?.layoutID, ru.id)
        XCTAssertEqual(controller.engine.rules["app|com.apple.finder"]?.layoutID, ru.id)
        XCTAssertEqual(controller.activeRuleOrigin, .manual)

        // Back to Terminal: Russian -> English restored.
        out = tick(controller, fake, terminal1, at: 4)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.layoutID, us.id)
        XCTAssertEqual(out.events.first?.origin, .window)
        XCTAssertEqual(fake.currentID, us.id)
        XCTAssertTrue(tick(controller, fake, terminal1, at: 5).isEmpty)

        // Back to Finder: English -> Russian restored.
        out = tick(controller, fake, finder1, at: 6)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.layoutID, ru.id)
        XCTAssertEqual(out.events.first?.origin, .window)
        XCTAssertEqual(fake.currentID, ru.id)
        XCTAssertTrue(tick(controller, fake, finder1, at: 7).isEmpty)

        // A new Finder window gets the app fallback (Russian) and does not invent a window rule.
        let finder2 = native("Finder", bundle: "com.apple.finder", window: 202, title: "Downloads")
        let rulesBefore = controller.engine.rules.count
        out = tick(controller, fake, finder2, at: 8)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.origin, .appFallback)
        XCTAssertEqual(out.events.first?.layoutID, ru.id)
        XCTAssertEqual(controller.engine.rules.count, rulesBefore)
        XCTAssertNil(controller.engine.rules[finder2.windowRuleID!])
    }

    func testNewWindowUsesAppFallbackAndManualChangeUpdatesThatWindowsRule() {
        let controller = LayoutMemoryController(applyTimeout: 1.0)
        let fake = makeFake(current: ru)
        let terminal1 = native("Terminal", bundle: "com.apple.Terminal", window: 101)
        let terminal2 = native("Terminal", bundle: "com.apple.Terminal", window: 102)

        // Seed an English app fallback and window 101 rule from a previous session.
        var seed = LayoutMemoryEngine()
        seed.record(layoutID: us.id, layoutName: us.name, for: terminal1, settings: AppSettings())
        controller.engine.rules = seed.rules

        // Window 102 has no rule; app fallback English is applied from current Russian.
        var out = tick(controller, fake, terminal2, at: 1)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.origin, .appFallback)
        XCTAssertEqual(out.events.first?.layoutID, us.id)
        XCTAssertEqual(fake.currentID, us.id)
        XCTAssertTrue(tick(controller, fake, terminal2, at: 2).isEmpty)

        // User changes window 102 to Russian: its window rule and Terminal's fallback update.
        fake.currentID = ru.id
        out = tick(controller, fake, terminal2, at: 3)
        XCTAssertEqual(out.events.map(\.kind), [.userChanged])
        XCTAssertEqual(controller.engine.rules[terminal2.windowRuleID!]?.layoutID, ru.id)
        XCTAssertEqual(controller.engine.rules["app|com.apple.Terminal"]?.layoutID, ru.id)
        XCTAssertEqual(controller.engine.rules[terminal1.windowRuleID!]?.layoutID, us.id)

        // Window 101 still restores English.
        out = tick(controller, fake, terminal1, at: 4)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.origin, .window)
        XCTAssertEqual(out.events.first?.layoutID, us.id)
        XCTAssertEqual(fake.currentID, us.id)

        // A brand-new window 103 gets the updated fallback (Russian).
        let terminal3 = native("Terminal", bundle: "com.apple.Terminal", window: 103)
        out = tick(controller, fake, terminal3, at: 6)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.origin, .appFallback)
        XCTAssertEqual(out.events.first?.layoutID, ru.id)
        XCTAssertEqual(fake.currentID, ru.id)
    }

    func testWebRuleOverridesWindowAndAppFallbackForUnseenChat() {
        let chatA = telegramChat("111")
        let chatB = telegramChat("222")
        var rules: [String: StoredRule] = [:]
        rules["app|com.google.Chrome"] = StoredRule(id: "app|com.google.Chrome", scope: .app, layoutID: us.id, layoutName: us.name, displayName: "Google Chrome", detail: "com.google.Chrome")
        rules[chatA.windowRuleID!] = StoredRule(id: chatA.windowRuleID!, scope: .window, layoutID: ge.id, layoutName: ge.name, displayName: "Telegram Web", detail: "Google Chrome · Window #7")
        rules[chatA.webRuleID!] = StoredRule(id: chatA.webRuleID!, scope: .web, layoutID: ru.id, layoutName: ru.name, displayName: "Telegram · chat 111", detail: "web.telegram.org/a#111")

        let controller = LayoutMemoryController(rules: rules, applyTimeout: 1.0)
        let fake = makeFake(current: us)

        // Unseen chat B falls back to the window rule (Georgian), not the app fallback.
        var out = tick(controller, fake, chatB, at: 1)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.origin, .window)
        XCTAssertEqual(out.events.first?.layoutID, ge.id)
        XCTAssertEqual(fake.currentID, ge.id)
        XCTAssertTrue(tick(controller, fake, chatB, at: 2).isEmpty)

        // Chat A uses its own web rule (Russian), overriding the window rule.
        out = tick(controller, fake, chatA, at: 3)
        XCTAssertEqual(out.events.first?.origin, .web)
        XCTAssertEqual(out.events.first?.layoutID, ru.id)
        XCTAssertEqual(fake.currentID, ru.id)
        XCTAssertTrue(tick(controller, fake, chatA, at: 4).isEmpty)
    }

    // MARK: Pausing, resuming, and suspension

    func testPausingStopsSwitchingAndLearningAndResumeReapplies() {
        var settings = AppSettings()
        settings.isEnabled = false
        let chatA = telegramChat("111")
        let chatB = telegramChat("222")
        var rules: [String: StoredRule] = [:]
        rules[chatA.webRuleID!] = StoredRule(id: chatA.webRuleID!, scope: .web, layoutID: ge.id, layoutName: ge.name, displayName: "Telegram · chat 111", detail: "web.telegram.org/a#111")

        let controller = LayoutMemoryController(rules: rules, settings: settings, applyTimeout: 1.0)
        let fake = makeFake(current: us)

        // Paused: entering chat A neither applies Georgian nor records anything.
        var out = tick(controller, fake, chatA, at: 1)
        XCTAssertTrue(out.isEmpty)
        XCTAssertEqual(fake.currentID, us.id)
        XCTAssertNil(controller.activeRuleID)
        XCTAssertEqual(controller.activeRuleOrigin, .none)
        XCTAssertEqual(controller.activeContext?.identityKey, chatA.identityKey)

        // Manual change while paused is not saved.
        fake.currentID = ru.id
        out = tick(controller, fake, chatA, at: 2)
        XCTAssertTrue(out.isEmpty)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ge.id)

        // Moving to unseen chat B while paused does not learn it.
        out = tick(controller, fake, chatB, at: 3)
        XCTAssertTrue(out.isEmpty)
        XCTAssertNil(controller.engine.rules[chatB.webRuleID!])
        XCTAssertEqual(fake.currentID, ru.id)

        // Resume on chat B: no rule exists, so the current layout is learned.
        controller.settings.isEnabled = true
        out = reevaluate(controller, fake, chatB, at: 4)
        XCTAssertEqual(out.events.map(\.kind), [.learned])
        XCTAssertEqual(controller.engine.rules[chatB.webRuleID!]?.layoutID, ru.id)

        // Back to chat A: saved Georgian is applied.
        out = tick(controller, fake, chatA, at: 5)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.layoutID, ge.id)
        XCTAssertEqual(fake.currentID, ge.id)
        XCTAssertTrue(tick(controller, fake, chatA, at: 6).isEmpty)
    }

    func testResumeOnExistingRuleAppliesIt() {
        let chatA = telegramChat("111")
        var rules: [String: StoredRule] = [:]
        rules[chatA.webRuleID!] = StoredRule(id: chatA.webRuleID!, scope: .web, layoutID: ge.id, layoutName: ge.name, displayName: "Telegram · chat 111", detail: "web.telegram.org/a#111")
        let controller = LayoutMemoryController(rules: rules, settings: AppSettings(isEnabled: false), applyTimeout: 1.0)
        let fake = makeFake(current: us)

        _ = tick(controller, fake, chatA, at: 1)
        controller.settings.isEnabled = true
        let out = reevaluate(controller, fake, chatA, at: 2)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.layoutID, ge.id)
        XCTAssertEqual(fake.currentID, ge.id)
    }

    func testContextNilSuspendsWithoutRecordingLayoutChangesInGilak() {
        let controller = LayoutMemoryController(applyTimeout: 1.0)
        let fake = makeFake(current: us)
        let chatA = telegramChat("111")

        // Learn US in chat A.
        _ = tick(controller, fake, chatA, at: 1)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, us.id)

        // Switch to Gilak itself and change layout there to Russian.
        fake.currentID = ru.id
        var out = tick(controller, fake, nil, at: 2)
        XCTAssertTrue(out.isEmpty)
        XCTAssertNil(controller.activeContext)
        XCTAssertEqual(controller.lastSeenContext?.identityKey, chatA.identityKey)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, us.id, "Layout changes inside Gilak must not leak into the previous app")

        // Back to chat A: it re-enters memory and restores US.
        out = tick(controller, fake, chatA, at: 3)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.layoutID, us.id)
        XCTAssertEqual(fake.currentID, us.id)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, us.id)
        XCTAssertTrue(tick(controller, fake, chatA, at: 4).isEmpty)
    }

    func testReevaluateWhileSuspendedDoesNotApplyAnything() {
        let chatA = telegramChat("111")
        var rules: [String: StoredRule] = [:]
        rules[chatA.webRuleID!] = StoredRule(id: chatA.webRuleID!, scope: .web, layoutID: ge.id, layoutName: ge.name, displayName: "Telegram · chat 111", detail: "web.telegram.org/a#111")
        let controller = LayoutMemoryController(rules: rules, applyTimeout: 1.0)
        let fake = makeFake(current: us)

        let out = reevaluate(controller, fake, nil, at: 1)
        XCTAssertTrue(out.isEmpty)
        XCTAssertTrue(fake.appliedIDs.isEmpty)
        XCTAssertNil(controller.activeContext)
    }

    // MARK: Pending switches and failures

    func testPendingSwitchTimeoutDoesNotCreateSpuriousManualRule() {
        let chatA = telegramChat("111")
        var rules: [String: StoredRule] = [:]
        rules[chatA.webRuleID!] = StoredRule(id: chatA.webRuleID!, scope: .web, layoutID: ge.id, layoutName: ge.name, displayName: "Telegram · chat 111", detail: "web.telegram.org/a#111")
        let controller = LayoutMemoryController(rules: rules, applyTimeout: 1.0)
        let fake = makeFake(current: us)
        fake.deferSwitch = true

        // Enter chat A: controller requests Georgian, TIS has not switched yet.
        var out = tick(controller, fake, chatA, at: 10)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(controller.pendingAppliedSourceID, ge.id)
        XCTAssertEqual(fake.currentID, us.id)

        // 0.3s later TIS still reports US: keep waiting, do not overwrite the rule.
        out = tick(controller, fake, chatA, at: 10.3)
        XCTAssertTrue(out.isEmpty)
        XCTAssertEqual(controller.pendingAppliedSourceID, ge.id)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ge.id)

        // Timeout: pending is abandoned and US is not saved as a manual change.
        out = tick(controller, fake, chatA, at: 11.5)
        XCTAssertTrue(out.isEmpty)
        XCTAssertNil(controller.pendingAppliedSourceID)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ge.id)

        // Subsequent tick stays quiet.
        out = tick(controller, fake, chatA, at: 11.7)
        XCTAssertTrue(out.isEmpty)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ge.id)
    }

    func testUserPickingThirdLayoutDuringPendingSwitchIsRecorded() {
        let chatA = telegramChat("111")
        var rules: [String: StoredRule] = [:]
        rules[chatA.webRuleID!] = StoredRule(id: chatA.webRuleID!, scope: .web, layoutID: ge.id, layoutName: ge.name, displayName: "Telegram · chat 111", detail: "web.telegram.org/a#111")
        let controller = LayoutMemoryController(rules: rules, applyTimeout: 1.0)
        let fake = makeFake(current: us)
        fake.deferSwitch = true

        _ = tick(controller, fake, chatA, at: 10)
        XCTAssertEqual(controller.pendingAppliedSourceID, ge.id)

        // User manually picks Russian before the Georgian switch lands.
        fake.currentID = ru.id
        let out = tick(controller, fake, chatA, at: 10.2)
        XCTAssertEqual(out.events.map(\.kind), [.userChanged])
        XCTAssertEqual(out.events.first?.layoutID, ru.id)
        XCTAssertNil(controller.pendingAppliedSourceID)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ru.id)
        XCTAssertEqual(controller.activeRuleOrigin, .manual)
    }

    func testLateSystemOverrideDuringGuardIsReassertedNotRecorded() {
        let chatA = telegramChat("111")
        var rules: [String: StoredRule] = [:]
        rules[chatA.webRuleID!] = StoredRule(id: chatA.webRuleID!, scope: .web, layoutID: ge.id, layoutName: ge.name, displayName: "Telegram · chat 111", detail: "web.telegram.org/a#111")
        let controller = LayoutMemoryController(rules: rules, applyTimeout: 1.0, guardDuration: 0.3)
        let fake = makeFake(current: us)

        // Restore Georgian on entry; TIS lands on it.
        var out = tick(controller, fake, chatA, at: 10)
        XCTAssertEqual(fake.currentID, ge.id)
        XCTAssertEqual(out.events.map(\.kind), [.restored])

        // Confirmation tick starts the guard window.
        out = tick(controller, fake, chatA, at: 10.05)
        XCTAssertTrue(out.isEmpty)
        XCTAssertEqual(controller.guardSourceID, ge.id)

        // macOS's own automatic input-source switching overrides to Russian
        // shortly after activation. Gilak should re-assert Georgian and
        // must not overwrite the saved rule.
        fake.currentID = ru.id
        out = tick(controller, fake, chatA, at: 10.1)
        XCTAssertTrue(out.events.isEmpty)
        XCTAssertFalse(out.rulesChanged)
        XCTAssertEqual(out.appliedLayoutID, ge.id)
        XCTAssertEqual(fake.currentID, ge.id)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ge.id)

        // Confirmation of the re-asserted layout, then guard expiry.
        out = tick(controller, fake, chatA, at: 10.15)
        XCTAssertTrue(out.isEmpty)
        out = tick(controller, fake, chatA, at: 10.5)
        XCTAssertTrue(out.isEmpty)
        XCTAssertNil(controller.guardSourceID)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ge.id)

        // After the guard expires, a real user change is saved normally.
        fake.currentID = ru.id
        out = tick(controller, fake, chatA, at: 10.6)
        XCTAssertEqual(out.events.map(\.kind), [.userChanged])
        XCTAssertEqual(out.events.first?.layoutID, ru.id)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ru.id)
    }

    func testApplyReturningFalseLogsUnavailableAndKeepsRule() {
        let chatA = telegramChat("111")
        var rules: [String: StoredRule] = [:]
        rules[chatA.webRuleID!] = StoredRule(id: chatA.webRuleID!, scope: .web, layoutID: ge.id, layoutName: ge.name, displayName: "Telegram · chat 111", detail: "web.telegram.org/a#111")
        let controller = LayoutMemoryController(rules: rules, applyTimeout: 1.0)
        let fake = makeFake(current: us)
        fake.nextApplySucceeds = false

        var out = tick(controller, fake, chatA, at: 1)
        XCTAssertEqual(out.events.map(\.kind), [.unavailable])
        XCTAssertEqual(out.events.first?.layoutID, ge.id)
        XCTAssertNil(controller.pendingAppliedSourceID)
        XCTAssertEqual(controller.activeRuleOrigin, .web)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ge.id)

        // Next tick does not overwrite the saved rule with the still-current US layout.
        out = tick(controller, fake, chatA, at: 2)
        XCTAssertTrue(out.isEmpty)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, ge.id)
    }

    func testRuleWithLayoutNotInstalledIsReportedUnavailable() {
        let chatA = telegramChat("111")
        var rules: [String: StoredRule] = [:]
        rules[chatA.webRuleID!] = StoredRule(id: chatA.webRuleID!, scope: .web, layoutID: "com.apple.keylayout.Missing", layoutName: "Missing Layout", displayName: "Telegram · chat 111", detail: "web.telegram.org/a#111")
        let controller = LayoutMemoryController(rules: rules, applyTimeout: 1.0)
        let fake = makeFake(current: us)

        let out = tick(controller, fake, chatA, at: 1)
        XCTAssertEqual(out.events.map(\.kind), [.unavailable])
        XCTAssertEqual(out.events.first?.layoutName, "Missing Layout")
        XCTAssertTrue(fake.appliedIDs.isEmpty)
        XCTAssertEqual(controller.activeRuleID, chatA.webRuleID)
        XCTAssertEqual(controller.engine.rules[chatA.webRuleID!]?.layoutID, "com.apple.keylayout.Missing")
    }

    // MARK: App-level and rule management

    func testAppLevelContextWithoutWindowUsesAppRule() {
        let controller = LayoutMemoryController(applyTimeout: 1.0)
        let fake = makeFake(current: us)
        let finder = FocusContext(bundleIdentifier: "com.apple.finder", appName: "Finder", pid: 50, windowNumber: nil, windowTitle: nil, web: nil)

        var out = tick(controller, fake, finder, at: 1)
        XCTAssertEqual(out.events.map(\.kind), [.learned])
        XCTAssertEqual(out.events.first?.scope, .app)
        XCTAssertEqual(controller.engine.rules["app|com.apple.finder"]?.layoutID, us.id)
        XCTAssertEqual(controller.activeRuleOrigin, .learned)

        fake.currentID = ru.id
        out = tick(controller, fake, finder, at: 2)
        XCTAssertEqual(out.events.map(\.kind), [.userChanged])
        XCTAssertEqual(out.events.first?.scope, .app)
        XCTAssertEqual(controller.engine.rules["app|com.apple.finder"]?.layoutID, ru.id)
        XCTAssertEqual(controller.engine.rules.count, 1)
    }

    func testDeleteActiveRuleClearsActiveOriginWithoutRelearning() {
        let controller = LayoutMemoryController(applyTimeout: 1.0)
        let fake = makeFake(current: us)
        let chatA = telegramChat("111")
        _ = tick(controller, fake, chatA, at: 1)
        let ruleID = chatA.webRuleID!

        controller.deleteRule(id: ruleID)
        XCTAssertNil(controller.engine.rules[ruleID])
        XCTAssertNil(controller.activeRuleID)
        XCTAssertEqual(controller.activeRuleOrigin, .none)

        // Same context remains active and is not immediately re-learned.
        let out = tick(controller, fake, chatA, at: 2)
        XCTAssertTrue(out.isEmpty)
        XCTAssertNil(controller.engine.rules[ruleID])

        // Leaving and coming back treats it as a fresh context.
        let chatB = telegramChat("222")
        _ = tick(controller, fake, chatB, at: 3)
        let back = tick(controller, fake, chatA, at: 4)
        XCTAssertEqual(back.events.map(\.kind), [.learned])
    }

    func testSetRuleLayoutAndRemoveAllRules() {
        let controller = LayoutMemoryController(applyTimeout: 1.0)
        let chatA = telegramChat("111")
        let fake = makeFake(current: us)
        _ = tick(controller, fake, chatA, at: 1)
        let ruleID = chatA.webRuleID!

        let updated = controller.setRuleLayout(ruleID: ruleID, layoutID: ru.id, layoutName: ru.name, now: Date(timeIntervalSince1970: 5))
        XCTAssertEqual(updated?.layoutID, ru.id)
        XCTAssertEqual(controller.engine.rules[ruleID]?.layoutID, ru.id)
        XCTAssertNil(controller.setRuleLayout(ruleID: "nope", layoutID: us.id, layoutName: us.name))

        controller.removeAllRules()
        XCTAssertTrue(controller.engine.rules.isEmpty)
        XCTAssertNil(controller.activeRuleID)
        XCTAssertEqual(controller.activeRuleOrigin, .none)
    }

    func testReevaluateAppliesEditedActiveRuleAndLogsRestored() {
        let controller = LayoutMemoryController(applyTimeout: 1.0)
        let chatA = telegramChat("111")
        let fake = makeFake(current: us)
        _ = tick(controller, fake, chatA, at: 1)
        _ = controller.setRuleLayout(ruleID: chatA.webRuleID!, layoutID: ge.id, layoutName: ge.name, now: Date(timeIntervalSince1970: 2))

        let out = reevaluate(controller, fake, chatA, at: 3)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.origin, .web)
        XCTAssertEqual(out.events.first?.layoutID, ge.id)
        XCTAssertEqual(fake.currentID, ge.id)
    }

    func testWindowIdentityIgnoresTitleChangesButDetectsWindowSwitch() {
        let controller = LayoutMemoryController(applyTimeout: 1.0)
        let fake = makeFake(current: us)
        let terminal1 = native("Terminal", bundle: "com.apple.Terminal", window: 101, title: "zsh")
        let terminal1Renamed = native("Terminal", bundle: "com.apple.Terminal", window: 101, title: "vim — README")
        let terminal2 = native("Terminal", bundle: "com.apple.Terminal", window: 102, title: "zsh")

        var out = tick(controller, fake, terminal1, at: 1)
        XCTAssertEqual(out.events.map(\.kind), [.learned])
        _ = tick(controller, fake, terminal1Renamed, at: 2)

        // A new window in the same app has an app fallback, applied because the carried layout differs.
        fake.currentID = ru.id
        out = tick(controller, fake, terminal2, at: 3)
        XCTAssertEqual(out.events.map(\.kind), [.restored])
        XCTAssertEqual(out.events.first?.origin, .appFallback)
        XCTAssertEqual(out.events.first?.layoutID, us.id)
        XCTAssertEqual(fake.currentID, us.id)
    }

    func testUnknownCurrentSourceIsNotLearnedOrApplied() {
        let controller = LayoutMemoryController(applyTimeout: 1.0)
        let fake = FakeLayouts(currentID: "com.apple.inputmethod.Emoji", available: [us, ge, ru])
        let chatA = telegramChat("111")

        let out = tick(controller, fake, chatA, at: 1)
        XCTAssertTrue(out.isEmpty)
        XCTAssertTrue(controller.engine.rules.isEmpty)
        XCTAssertEqual(controller.activeRuleOrigin, .none)
        XCTAssertNil(controller.activeRuleID)
    }
}
