import XCTest
@testable import GilakCore

final class ModelAndPersistenceTests: XCTestCase {
    // MARK: Layout presentation

    func testKnownLayoutCodesAndFlags() {
        let us = LayoutPresentation.describe(id: "com.apple.keylayout.US", languages: ["en"])
        XCTAssertEqual(us.shortCode, "EN")
        XCTAssertEqual(us.flag, "🇺🇸")

        let georgian = LayoutPresentation.describe(id: "com.apple.keylayout.Georgian-QWERTY", languages: ["ka", "en"])
        XCTAssertEqual(georgian.shortCode, "GE")
        XCTAssertEqual(georgian.flag, "🇬🇪")

        let russian = LayoutPresentation.describe(id: "com.apple.keylayout.Russian-Phonetic", languages: ["ru"])
        XCTAssertEqual(russian.shortCode, "RU")
        XCTAssertEqual(russian.flag, "🇷🇺")

        let british = LayoutPresentation.describe(id: "com.apple.keylayout.British", languages: ["en"])
        XCTAssertEqual(british.shortCode, "EN")
        XCTAssertEqual(british.flag, "🇬🇧")

        let abc = LayoutPresentation.describe(id: "com.apple.keylayout.ABC", languages: ["en"])
        XCTAssertEqual(abc.shortCode, "EN")

        let pinyin = LayoutPresentation.describe(id: "com.apple.inputmethod.SCIM.ITABC", languages: ["zh"])
        XCTAssertEqual(pinyin.shortCode, "ZH")
        XCTAssertEqual(pinyin.flag, "🇨🇳")
    }

    func testLayoutFallbacksUseLanguagesThenIdentifier() {
        let german = LayoutPresentation.describe(id: "com.example.custom", languages: ["de-DE"])
        XCTAssertEqual(german.shortCode, "DE")
        XCTAssertEqual(german.flag, "🇩🇪")

        let withoutLanguages = LayoutPresentation.describe(id: "com.example.customlayout", languages: [])
        XCTAssertEqual(withoutLanguages.shortCode, "CU")
        XCTAssertEqual(withoutLanguages.flag, "🌐")
    }

    func testInputSourceStoresPresentation() {
        let source = InputSource(id: "com.apple.keylayout.Georgian-QWERTY", name: "Georgian – QWERTY", languages: ["ka"])
        XCTAssertEqual(source.id, "com.apple.keylayout.Georgian-QWERTY")
        XCTAssertEqual(source.shortCode, "GE")
        XCTAssertEqual(source.flag, "🇬🇪")
    }

    // MARK: FocusContext display helpers

    func testFocusContextDisplayHelpers() throws {
        let web = try XCTUnwrap(WebContextParser.parse("https://web.telegram.org/a/#42"))
        let webContext = FocusContext(bundleIdentifier: "com.google.Chrome", appName: "Google Chrome", pid: 1, windowNumber: 12, windowTitle: "Telegram Web", web: web)
        XCTAssertEqual(webContext.displayName, "Telegram · chat 42")
        XCTAssertEqual(webContext.detailLine, "Google Chrome · https://web.telegram.org/a/#42")
        XCTAssertEqual(webContext.scopeDescription, "Web chat")
        XCTAssertEqual(webContext.compactName, "Telegram")

        let windowContext = FocusContext(bundleIdentifier: "com.apple.Terminal", appName: "Terminal", pid: 2, windowNumber: 9, windowTitle: "  zsh — project  ")
        XCTAssertEqual(windowContext.displayName, "zsh — project")
        XCTAssertEqual(windowContext.detailLine, "Terminal · Window #9")
        XCTAssertEqual(windowContext.scopeDescription, "Window")

        let blankTitle = FocusContext(bundleIdentifier: "com.apple.finder", appName: "Finder", pid: 3, windowNumber: 4, windowTitle: "   ")
        XCTAssertEqual(blankTitle.displayName, "Finder")

        let appOnly = FocusContext(bundleIdentifier: "com.apple.finder", appName: "Finder", pid: 4)
        XCTAssertEqual(appOnly.displayName, "Finder")
        XCTAssertEqual(appOnly.detailLine, "Finder")
        XCTAssertEqual(appOnly.scopeDescription, "App")
    }

    func testFocusContextCodableRoundTrip() throws {
        let web = try XCTUnwrap(WebContextParser.parse("https://web.telegram.org/a/#-100999"))
        let context = FocusContext(
            bundleIdentifier: "com.google.Chrome.app.test",
            appName: "Telegram Web",
            pid: 77,
            windowNumber: 555,
            windowTitle: "Telegram Web",
            web: web,
            capturedAt: Date(timeIntervalSince1970: 12_345)
        )
        let data = try JSONEncoder().encode(context)
        let decoded = try JSONDecoder().decode(FocusContext.self, from: data)
        XCTAssertEqual(decoded, context)
        XCTAssertEqual(decoded.web?.ruleID, web.ruleID)
    }

    // MARK: Settings

    func testSettingsDefaultsAndPartialDecoding() throws {
        let defaults = AppSettings()
        XCTAssertTrue(defaults.isEnabled)
        XCTAssertTrue(defaults.rememberWebContexts)
        XCTAssertTrue(defaults.rememberPerWindow)
        XCTAssertTrue(defaults.applyAppFallback)
        XCTAssertEqual(defaults.pollInterval, 0.4, accuracy: 0.0001)
        XCTAssertEqual(defaults.clampedPollInterval, 0.4, accuracy: 0.0001)

        let json = #"{"rememberWebContexts": false, "pollInterval": 9}"#.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(AppSettings.self, from: json)
        XCTAssertTrue(decoded.isEnabled, "Missing fields should fall back to defaults")
        XCTAssertFalse(decoded.rememberWebContexts)
        XCTAssertTrue(decoded.rememberPerWindow)
        XCTAssertTrue(decoded.applyAppFallback)
        XCTAssertEqual(decoded.clampedPollInterval, 2.0, accuracy: 0.0001)

        var tooFast = AppSettings()
        tooFast.pollInterval = 0.01
        XCTAssertEqual(tooFast.clampedPollInterval, 0.2, accuracy: 0.0001)
    }

    func testSettingsStoreRoundTrip() {
        let suiteName = "GilakTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        var settings = AppSettings()
        settings.pollInterval = 0.8
        settings.applyAppFallback = false
        settings.isEnabled = false
        SettingsStore.save(settings, to: defaults)
        let loaded = SettingsStore.load(from: defaults)
        XCTAssertEqual(loaded, settings)

        defaults.removeObject(forKey: SettingsStore.defaultKey)
        XCTAssertEqual(SettingsStore.load(from: defaults), AppSettings())
    }

    func testSettingsStoreMigratesLegacyKey() throws {
        let suiteName = "GilakTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        var settings = AppSettings()
        settings.pollInterval = 0.8
        settings.rememberPerWindow = false
        settings.isEnabled = false
        defaults.set(try JSONEncoder().encode(settings), forKey: SettingsStore.legacyKey)
        XCTAssertNil(defaults.data(forKey: SettingsStore.defaultKey))

        let loaded = SettingsStore.load(from: defaults)
        XCTAssertEqual(loaded, settings)
        XCTAssertNotNil(defaults.data(forKey: SettingsStore.defaultKey))
        XCTAssertNil(defaults.data(forKey: SettingsStore.legacyKey))
    }

    // MARK: Persistence

    private func makeTempDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("GilakTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testStatePersistenceRoundTrip() throws {
        let directory = try makeTempDirectory()
        let persistence = StatePersistence(directory: directory)
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let rule = StoredRule(
            id: "web|web.telegram.org|/a#42",
            scope: .web,
            layoutID: "com.apple.keylayout.Georgian-QWERTY",
            layoutName: "Georgian – QWERTY",
            displayName: "Telegram · chat 42",
            detail: "web.telegram.org/a#42",
            host: "web.telegram.org",
            route: "/a#42",
            url: "https://web.telegram.org/a/#42",
            createdAt: date,
            updatedAt: date.addingTimeInterval(5)
        )
        let state = PersistedState(rules: [rule.id: rule])
        try persistence.save(state)

        let loaded = persistence.load()
        XCTAssertEqual(loaded.rules.count, 1)
        XCTAssertEqual(loaded.rules[rule.id]?.layoutID, rule.layoutID)
        XCTAssertEqual(loaded.rules[rule.id]?.displayName, rule.displayName)
        XCTAssertEqual(loaded.rules[rule.id]?.createdAt, date)
        XCTAssertEqual(loaded.schemaVersion, 2)
        XCTAssertTrue(FileManager.default.fileExists(atPath: persistence.fileURL.path))
    }

    func testDefaultStatePersistenceMigratesLegacyKeyContextFolder() throws {
        let base = try makeTempDirectory()
        let fm = FileManager.default
        let legacyDir = base.appendingPathComponent("KeyContext", isDirectory: true)
        try fm.createDirectory(at: legacyDir, withIntermediateDirectories: true)

        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let rule = StoredRule(
            id: "web|example.com|/",
            scope: .web,
            layoutID: "com.apple.keylayout.US",
            displayName: "example.com",
            detail: "example.com/",
            createdAt: date,
            updatedAt: date
        )
        try StatePersistence(directory: legacyDir).save(PersistedState(rules: [rule.id: rule]))

        let migrated = StatePersistence.makeDefault(baseDirectory: base)
        let expectedURL = base.appendingPathComponent("Gilak", isDirectory: true).appendingPathComponent("state.json")
        XCTAssertEqual(migrated.fileURL, expectedURL)
        XCTAssertEqual(migrated.load().rules[rule.id]?.layoutID, rule.layoutID)
        XCTAssertTrue(fm.fileExists(atPath: expectedURL.path))
        XCTAssertFalse(fm.fileExists(atPath: legacyDir.path))
    }

    func testDefaultStatePersistenceDoesNotOverwriteExistingGilakState() throws {
        let base = try makeTempDirectory()
        let fm = FileManager.default
        let legacyDir = base.appendingPathComponent("KeyContext", isDirectory: true)
        let newDir = base.appendingPathComponent("Gilak", isDirectory: true)
        try fm.createDirectory(at: legacyDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: newDir, withIntermediateDirectories: true)

        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let legacyRule = StoredRule(id: "web|legacy.example|/", scope: .web, layoutID: "com.apple.keylayout.US", displayName: "legacy", detail: "legacy.example/", createdAt: date, updatedAt: date)
        let newRule = StoredRule(id: "web|new.example|/", scope: .web, layoutID: "com.apple.keylayout.Georgian-QWERTY", displayName: "new", detail: "new.example/", createdAt: date, updatedAt: date)
        try StatePersistence(directory: legacyDir).save(PersistedState(rules: [legacyRule.id: legacyRule]))
        try StatePersistence(directory: newDir).save(PersistedState(rules: [newRule.id: newRule]))

        let persistence = StatePersistence.makeDefault(baseDirectory: base)
        XCTAssertEqual(persistence.load().rules[newRule.id]?.layoutID, newRule.layoutID)
        XCTAssertNil(persistence.load().rules[legacyRule.id])
        XCTAssertTrue(fm.fileExists(atPath: legacyDir.appendingPathComponent("state.json").path))
    }

    func testLegacyActivityAndLastUsedDataAreIgnoredAndDropped() throws {
        let directory = try makeTempDirectory()
        let persistence = StatePersistence(directory: directory)
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let rule = StoredRule(
            id: "web|example.com|/",
            scope: .web,
            layoutID: "com.apple.keylayout.US",
            displayName: "example.com",
            detail: "example.com/",
            createdAt: date,
            updatedAt: date
        )
        try persistence.save(PersistedState(rules: [rule.id: rule]))

        // Simulate an old state.json with activity history and lastUsedAt.
        let data = try Data(contentsOf: persistence.fileURL)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        var rules = try XCTUnwrap(object["rules"] as? [String: Any])
        var rawRule = try XCTUnwrap(rules[rule.id] as? [String: Any])
        rawRule["lastUsedAt"] = "2023-11-14T22:13:30Z"
        rules[rule.id] = rawRule
        object["rules"] = rules
        object["activity"] = [
            ["kind": "restored", "title": "example.com", "detail": "Restored U.S."]
        ]
        try JSONSerialization.data(withJSONObject: object).write(to: persistence.fileURL)

        let loaded = persistence.load()
        XCTAssertEqual(loaded.rules[rule.id]?.layoutID, rule.layoutID)

        try persistence.save(loaded)
        let rewritten = try String(contentsOf: persistence.fileURL, encoding: .utf8)
        XCTAssertFalse(rewritten.contains("\"activity\""))
        XCTAssertFalse(rewritten.contains("lastUsedAt"))
    }

    func testPersistenceMissingOrCorruptFileReturnsEmptyState() throws {
        let directory = try makeTempDirectory()
        let persistence = StatePersistence(directory: directory)
        XCTAssertEqual(persistence.load(), PersistedState())

        try Data("not json".utf8).write(to: persistence.fileURL)
        XCTAssertEqual(persistence.load(), PersistedState())
    }

    // MARK: Private windows

    func testPrivateWindowDetector() {
        XCTAssertTrue(PrivateWindowDetector.isPrivateWindowTitle("Example Domain - Google Chrome (Incognito)"))
        XCTAssertTrue(PrivateWindowDetector.isPrivateWindowTitle("New Incognito Tab - Google Chrome"))
        XCTAssertTrue(PrivateWindowDetector.isPrivateWindowTitle("New Incognito Tab - Google Chrome (Incognito)"))
        XCTAssertTrue(PrivateWindowDetector.isPrivateWindowTitle("New Private Tab - Firefox"))
        XCTAssertTrue(PrivateWindowDetector.isPrivateWindowTitle("New InPrivate tab - Microsoft Edge"))

        XCTAssertFalse(PrivateWindowDetector.isPrivateWindowTitle("incognito - Google Search - Google Chrome"))
        XCTAssertFalse(PrivateWindowDetector.isPrivateWindowTitle("Example Domain - Google Chrome"))
        XCTAssertFalse(PrivateWindowDetector.isPrivateWindowTitle("New Tab - Google Chrome"))
        XCTAssertFalse(PrivateWindowDetector.isPrivateWindowTitle(""))
        XCTAssertFalse(PrivateWindowDetector.isPrivateWindowTitle(nil))
    }
}
