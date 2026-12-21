import XCTest
@testable import GilakCore

final class LayoutMemoryEngineTests: XCTestCase {
    private let us = InputSource(id: "com.apple.keylayout.US", name: "U.S.", languages: ["en"])
    private let ge = InputSource(id: "com.apple.keylayout.Georgian-QWERTY", name: "Georgian – QWERTY", languages: ["ka"])
    private let ru = InputSource(id: "com.apple.keylayout.Russian-Phonetic", name: "Russian – Phonetic", languages: ["ru"])

    private func webContext(_ chat: String, window: UInt32 = 7, bundle: String = "com.google.Chrome", app: String = "Google Chrome") -> FocusContext {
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

    private func windowContext(app: String, bundle: String, window: UInt32, title: String? = nil) -> FocusContext {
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

    // MARK: Precedence

    func testResolutionPrecedenceWebThenWindowThenApp() {
        let context = webContext("123")
        let now = Date(timeIntervalSince1970: 1_000)
        var engine = LayoutMemoryEngine()
        engine.rules[context.appRuleID] = StoredRule(id: context.appRuleID, scope: .app, layoutID: us.id, layoutName: us.name, displayName: "Chrome", detail: "com.google.Chrome")
        engine.rules[context.windowRuleID!] = StoredRule(id: context.windowRuleID!, scope: .window, layoutID: ge.id, layoutName: ge.name, displayName: "Telegram Web", detail: "Chrome · Window #7")
        engine.rules[context.webRuleID!] = StoredRule(id: context.webRuleID!, scope: .web, layoutID: ru.id, layoutName: ru.name, displayName: "Telegram · chat 123", detail: "web.telegram.org/a#123")

        var settings = AppSettings()
        XCTAssertEqual(engine.resolution(for: context, settings: settings)?.rule.layoutID, ru.id)
        XCTAssertEqual(engine.resolution(for: context, settings: settings)?.origin, .web)

        settings.rememberWebContexts = false
        XCTAssertEqual(engine.resolution(for: context, settings: settings)?.rule.layoutID, ge.id)
        XCTAssertEqual(engine.resolution(for: context, settings: settings)?.origin, .window)

        settings.rememberPerWindow = false
        XCTAssertEqual(engine.resolution(for: context, settings: settings)?.rule.layoutID, us.id)
        XCTAssertEqual(engine.resolution(for: context, settings: settings)?.origin, .appFallback)

        settings.applyAppFallback = false
        XCTAssertNil(engine.resolution(for: context, settings: settings))

        _ = now
    }

    func testResolutionSkipsDisabledWebRuleEvenWhenEnabledAgainLater() {
        let context = webContext("555")
        var engine = LayoutMemoryEngine()
        engine.rules[context.webRuleID!] = StoredRule(id: context.webRuleID!, scope: .web, layoutID: ru.id, displayName: "Telegram", detail: "web.telegram.org/a#555")
        var settings = AppSettings(rememberWebContexts: false)
        XCTAssertNil(engine.resolution(for: context, settings: settings))
        settings.rememberWebContexts = true
        XCTAssertEqual(engine.resolution(for: context, settings: settings)?.rule.layoutID, ru.id)
    }

    // MARK: Recording

    func testManualWebChangeUpdatesOnlyWebRule() {
        let context = webContext("-1001234567890")
        var engine = LayoutMemoryEngine()
        let settings = AppSettings()
        let now = Date(timeIntervalSince1970: 5_000)

        let first = engine.record(layoutID: us.id, layoutName: us.name, for: context, now: now, settings: settings)
        XCTAssertTrue(first.created)
        XCTAssertEqual(first.rule.scope, .web)
        XCTAssertEqual(first.rule.displayName, "Telegram · chat -1001234567890")
        XCTAssertEqual(first.rule.detail, "web.telegram.org/a#-1001234567890")
        XCTAssertNil(first.updatedAppFallbackID)
        XCTAssertEqual(engine.rules.count, 1)

        let second = engine.record(layoutID: ru.id, layoutName: ru.name, for: context, now: now.addingTimeInterval(5), settings: settings)
        XCTAssertFalse(second.created)
        XCTAssertEqual(second.rule.layoutID, ru.id)
        XCTAssertEqual(second.rule.createdAt, now)
        XCTAssertEqual(second.rule.updatedAt, now.addingTimeInterval(5))
        XCTAssertEqual(second.rule.displayName, "Telegram · chat -1001234567890")
        XCTAssertEqual(engine.rules.count, 1)
        XCTAssertNil(engine.rules[context.windowRuleID!])
        XCTAssertNil(engine.rules[context.appRuleID])
    }

    func testWindowChangeUpdatesWindowAndAppFallback() {
        let context = windowContext(app: "Finder", bundle: "com.apple.finder", window: 201, title: "Documents")
        var engine = LayoutMemoryEngine()
        let settings = AppSettings()
        let now = Date(timeIntervalSince1970: 6_000)

        let first = engine.record(layoutID: us.id, layoutName: us.name, for: context, now: now, settings: settings)
        XCTAssertEqual(first.rule.scope, .window)
        XCTAssertEqual(first.rule.displayName, "Documents")
        XCTAssertEqual(first.rule.detail, "Finder · Window #201")
        XCTAssertEqual(first.updatedAppFallbackID, "app|com.apple.finder")
        XCTAssertEqual(engine.rules.count, 2)

        let second = engine.record(layoutID: ru.id, layoutName: ru.name, for: context, now: now.addingTimeInterval(2), settings: settings)
        XCTAssertEqual(second.rule.layoutID, ru.id)
        XCTAssertEqual(engine.rules["app|com.apple.finder"]?.layoutID, ru.id)
        XCTAssertEqual(second.rule.createdAt, now)
        XCTAssertEqual(second.rule.updatedAt, now.addingTimeInterval(2))
    }

    func testWebMemoryDisabledRecordsWindowAndFallbackInstead() {
        let context = webContext("42")
        var engine = LayoutMemoryEngine()
        let settings = AppSettings(rememberWebContexts: false)
        let result = engine.record(layoutID: ge.id, layoutName: ge.name, for: context, settings: settings)

        XCTAssertEqual(result.rule.scope, .window)
        XCTAssertEqual(result.rule.id, context.windowRuleID)
        XCTAssertNil(engine.rules[context.webRuleID!])
        XCTAssertEqual(engine.rules[context.appRuleID]?.layoutID, ge.id)
        XCTAssertEqual(engine.resolution(for: context, settings: settings)?.rule.id, context.windowRuleID)
    }

    func testPerWindowDisabledUsesAppRule() {
        let context = windowContext(app: "Terminal", bundle: "com.apple.Terminal", window: 10)
        var engine = LayoutMemoryEngine()
        let settings = AppSettings(rememberPerWindow: false)
        let result = engine.record(layoutID: us.id, layoutName: us.name, for: context, settings: settings)
        XCTAssertEqual(result.rule.scope, .app)
        XCTAssertEqual(result.rule.id, "app|com.apple.Terminal")
        XCTAssertEqual(engine.rules.count, 1)
    }

    func testApplyAppFallbackDisabledDoesNotOverwriteExistingAppFallback() {
        let windowA = windowContext(app: "Terminal", bundle: "com.apple.Terminal", window: 10)
        let windowB = windowContext(app: "Terminal", bundle: "com.apple.Terminal", window: 11)
        var engine = LayoutMemoryEngine()
        engine.rules["app|com.apple.Terminal"] = StoredRule(id: "app|com.apple.Terminal", scope: .app, layoutID: ru.id, layoutName: ru.name, displayName: "Terminal", detail: "com.apple.Terminal")
        let settings = AppSettings(applyAppFallback: false)

        XCTAssertNil(engine.resolution(for: windowA, settings: settings))
        let result = engine.record(layoutID: us.id, layoutName: us.name, for: windowA, settings: settings)
        XCTAssertEqual(result.rule.scope, .window)
        XCTAssertNil(result.updatedAppFallbackID)
        XCTAssertEqual(engine.rules["app|com.apple.Terminal"]?.layoutID, ru.id)

        // A different window still does not use the fallback while the setting is off.
        XCTAssertNil(engine.resolution(for: windowB, settings: settings))
        // Re-enabling fallback makes the preserved app rule available again.
        var enabled = settings
        enabled.applyAppFallback = true
        XCTAssertEqual(engine.resolution(for: windowB, settings: enabled)?.rule.layoutID, ru.id)
    }

    func testRecordPreservesLayoutNameWhenSameLayoutAndNameMissing() {
        let context = windowContext(app: "Finder", bundle: "com.apple.finder", window: 1)
        var engine = LayoutMemoryEngine()
        let settings = AppSettings()
        engine.record(layoutID: us.id, layoutName: "U.S.", for: context, settings: settings)
        let same = engine.record(layoutID: us.id, layoutName: nil, for: context, settings: settings)
        XCTAssertEqual(same.rule.layoutName, "U.S.")

        let changed = engine.record(layoutID: ru.id, layoutName: nil, for: context, settings: settings)
        XCTAssertNil(changed.rule.layoutName)
    }

    func testSetLayoutAndDelete() {
        let context = windowContext(app: "Finder", bundle: "com.apple.finder", window: 1)
        var engine = LayoutMemoryEngine()
        let now = Date(timeIntervalSince1970: 10_000)
        engine.record(layoutID: us.id, layoutName: us.name, for: context, now: now, settings: AppSettings())
        let id = context.windowRuleID!
        let updated = engine.setLayout(ruleID: id, layoutID: ru.id, layoutName: ru.name, now: now.addingTimeInterval(10))
        XCTAssertEqual(updated?.layoutID, ru.id)
        XCTAssertEqual(updated?.createdAt, now)
        XCTAssertEqual(updated?.updatedAt, now.addingTimeInterval(10))
        XCTAssertNil(engine.setLayout(ruleID: "missing", layoutID: ru.id, layoutName: ru.name))

        engine.removeRule(id: id)
        XCTAssertNil(engine.rules[id])
        engine.removeAllRules()
        XCTAssertTrue(engine.rules.isEmpty)
    }

    func testPrimaryTargetAndScopeHelpers() {
        let context = webContext("1")
        XCTAssertEqual(context.primaryScope, .web)
        XCTAssertEqual(context.primaryRuleID, context.webRuleID)
        XCTAssertEqual(context.identityKey, "com.google.Chrome|7|web|web.telegram.org|/a#1")

        var noWindowWeb = context
        noWindowWeb.windowNumber = nil
        XCTAssertEqual(noWindowWeb.primaryScope, .web)
        XCTAssertNil(noWindowWeb.windowRuleID)

        var appOnly = context
        appOnly.windowNumber = nil
        appOnly.web = nil
        XCTAssertEqual(appOnly.primaryScope, .app)
        XCTAssertEqual(appOnly.primaryRuleID, "app|com.google.Chrome")
        XCTAssertEqual(appOnly.identityKey, "com.google.Chrome|app|none")
    }

    func testStoredRuleScopeFiltering() {
        let web = webContext("1")
        let window = windowContext(app: "Terminal", bundle: "com.apple.Terminal", window: 1)
        var engine = LayoutMemoryEngine()
        engine.record(layoutID: us.id, layoutName: us.name, for: web, settings: AppSettings())
        engine.record(layoutID: us.id, layoutName: us.name, for: window, settings: AppSettings())
        XCTAssertEqual(engine.rules(in: .web).count, 1)
        XCTAssertEqual(engine.rules(in: .window).count, 1)
        XCTAssertEqual(engine.rules(in: .app).count, 1)
    }
}
