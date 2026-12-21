import XCTest
@testable import GilakCore

final class WebContextParserTests: XCTestCase {
    func testTelegramNumericChatWithTrailingSlashAndQuery() throws {
        let url = try XCTUnwrap(URL(string: "https://web.telegram.org/a/?foo=bar#-1001234567890"))
        let web = try XCTUnwrap(WebContextParser.parse(url))
        XCTAssertEqual(web.host, "web.telegram.org")
        XCTAssertEqual(web.route, "/a#-1001234567890")
        XCTAssertEqual(web.displayTitle, "Telegram · chat -1001234567890")
        XCTAssertEqual(web.kind, .telegram)
        XCTAssertEqual(web.ruleID, "web|web.telegram.org|/a#-1001234567890")
        XCTAssertEqual(web.canonicalURL, "web.telegram.org/a#-1001234567890")
        XCTAssertTrue(web.isTelegramChat)
        XCTAssertEqual(web.compactName, "Telegram")
    }

    func testTelegramFragmentIsPreservedVerbatim() throws {
        let url = try XCTUnwrap(URL(string: "https://web.telegram.org/a/#111/"))
        let web = try XCTUnwrap(WebContextParser.parse(url))
        XCTAssertEqual(web.route, "/a#111/")
        XCTAssertEqual(web.ruleID, "web|web.telegram.org|/a#111/")
    }

    func testTelegramUsernameAndKClient() throws {
        let username = try XCTUnwrap(WebContextParser.parse("https://web.telegram.org/a/#@durov"))
        XCTAssertEqual(username.displayTitle, "Telegram · chat @durov")
        XCTAssertEqual(username.route, "/a#@durov")
        XCTAssertTrue(username.isTelegramChat)

        let kClient = try XCTUnwrap(WebContextParser.parse("https://web.telegram.org/k/#123456"))
        XCTAssertEqual(kClient.route, "/k#123456")
        XCTAssertEqual(kClient.displayTitle, "Telegram · chat 123456")
        XCTAssertNotEqual(kClient.ruleID, username.ruleID)
        XCTAssertEqual(kClient.ruleID, "web|web.telegram.org|/k#123456")
    }

    func testTelegramForumTopicIsPartOfKeyAndTitle() throws {
        let web = try XCTUnwrap(WebContextParser.parse("https://web.telegram.org/a/#-100123_42"))
        XCTAssertEqual(web.route, "/a#-100123_42")
        XCTAssertEqual(web.displayTitle, "Telegram · chat -100123_42")
        XCTAssertTrue(web.isTelegramChat)
    }

    func testTelegramNonChatPages() throws {
        let home = try XCTUnwrap(WebContextParser.parse("https://web.telegram.org/"))
        XCTAssertEqual(home.route, "/")
        XCTAssertEqual(home.displayTitle, "Telegram Web")
        XCTAssertFalse(home.isTelegramChat)

        let client = try XCTUnwrap(WebContextParser.parse("https://web.telegram.org/a/"))
        XCTAssertEqual(client.route, "/a")
        XCTAssertEqual(client.displayTitle, "Telegram Web · /a")
        XCTAssertFalse(client.isTelegramChat)

        let invite = try XCTUnwrap(WebContextParser.parse("https://web.telegram.org/a/#?tgaddr=abc"))
        XCTAssertEqual(invite.route, "/a#?tgaddr=abc")
        XCTAssertFalse(invite.isTelegramChat)
        XCTAssertNotEqual(invite.ruleID, client.ruleID)
    }

    func testTelegramWWWIsStripped() throws {
        let web = try XCTUnwrap(WebContextParser.parse("https://www.web.telegram.org/a/#42"))
        XCTAssertEqual(web.host, "web.telegram.org")
        XCTAssertEqual(web.ruleID, "web|web.telegram.org|/a#42")
        XCTAssertTrue(web.isTelegramChat)
    }

    func testGenericURLDropsQueryAndTrackingHostNormalization() throws {
        let url = try XCTUnwrap(URL(string: "https://www.Example.COM:8443/path//to/?utm_source=x&a=1#Section%202"))
        let web = try XCTUnwrap(WebContextParser.parse(url))
        XCTAssertEqual(web.host, "example.com")
        XCTAssertEqual(web.route, "/path/to#Section 2")
        XCTAssertEqual(web.ruleID, "web|example.com|/path/to#Section 2")
        XCTAssertEqual(web.kind, .generic)
        XCTAssertEqual(web.rawURL, url.absoluteString)
        XCTAssertFalse(web.isTelegramChat)
        XCTAssertTrue(web.displayTitle.hasPrefix("example.com · /path/to#Section 2"))
    }

    func testGenericRootAndTrailingSlash() throws {
        let root = try XCTUnwrap(WebContextParser.parse("https://example.com/?x=1"))
        XCTAssertEqual(root.route, "/")
        XCTAssertEqual(root.ruleID, "web|example.com|/")
        XCTAssertEqual(root.displayTitle, "example.com")

        let path = try XCTUnwrap(WebContextParser.parse("https://example.com/docs/"))
        XCTAssertEqual(path.route, "/docs")
        XCTAssertEqual(path.displayTitle, "example.com · /docs")
    }

    func testGenericTwoURLsWithDifferentQueryShareRuleButDifferentHashDoNot() throws {
        let a = try XCTUnwrap(WebContextParser.parse("https://app.example.com/workspace?tab=1"))
        let b = try XCTUnwrap(WebContextParser.parse("https://app.example.com/workspace/?tab=2&utm=foo"))
        let c = try XCTUnwrap(WebContextParser.parse("https://app.example.com/workspace#/channels/general"))
        XCTAssertEqual(a.ruleID, b.ruleID)
        XCTAssertNotEqual(a.ruleID, c.ruleID)
        XCTAssertEqual(c.route, "/workspace#/channels/general")
        XCTAssertEqual(c.ruleID, "web|app.example.com|/workspace#/channels/general")
    }

    func testGenericDisplayRouteTruncation() throws {
        let longHash = String(repeating: "a", count: 80)
        let web = try XCTUnwrap(WebContextParser.parse("https://example.com/#\(longHash)"))
        XCTAssertTrue(web.displayTitle.hasSuffix("…"))
        XCTAssertLessThan(web.displayTitle.count, 65)
    }

    func testNonDocumentSchemesAndMalformedStringsAreRejected() {
        for raw in [
            "file:///Users/alex/index.html",
            "about:blank",
            "about:srcdoc",
            "devtools://devtools/bundled/inspector.html",
            "mailto:test@example.com",
            "javascript:alert(1)",
            "data:text/html,hello",
            "not a url",
            "",
            "https://",
            "http:///path"
        ] {
            XCTAssertNil(WebContextParser.parse(raw), "Expected nil for \(raw)")
        }
    }

    func testChromeNewTabIsItsOwnWebContext() throws {
        let web = try XCTUnwrap(WebContextParser.parse("chrome://newtab/"))
        XCTAssertEqual(web.host, "chrome://newtab")
        XCTAssertEqual(web.route, "/")
        XCTAssertEqual(web.ruleID, "web|chrome://newtab|/")
        XCTAssertEqual(web.canonicalURL, "chrome://newtab/")
        XCTAssertEqual(web.displayTitle, "Chrome · New Tab")
        XCTAssertEqual(web.compactName, "New Tab")
        XCTAssertEqual(web.kind, .browserInternal)
        XCTAssertFalse(web.isTelegramChat)

        // Query strings are still ignored, and a missing trailing slash is normalized.
        let withQuery = try XCTUnwrap(WebContextParser.parse("chrome://newtab/?foo=1"))
        XCTAssertEqual(withQuery.ruleID, web.ruleID)
        XCTAssertNotEqual(web.ruleID, "web|example.com|/")
    }

    func testChromeInternalPagesUseHostPathAndFragment() throws {
        let settings = try XCTUnwrap(WebContextParser.parse("chrome://settings/appearance/?foo=1#theme"))
        XCTAssertEqual(settings.host, "chrome://settings")
        XCTAssertEqual(settings.route, "/appearance#theme")
        XCTAssertEqual(settings.ruleID, "web|chrome://settings|/appearance#theme")
        XCTAssertEqual(settings.displayTitle, "Chrome · Settings · /appearance#theme")
        XCTAssertEqual(settings.compactName, "Settings")
        XCTAssertEqual(settings.kind, .browserInternal)

        let extensions = try XCTUnwrap(WebContextParser.parse("chrome://extensions/"))
        XCTAssertEqual(extensions.ruleID, "web|chrome://extensions|/")
        XCTAssertEqual(extensions.displayTitle, "Chrome · Extensions")
        XCTAssertNotEqual(extensions.ruleID, settings.ruleID)
    }

    func testOtherInternalBrowserSchemesAndAboutNewTab() throws {
        let edge = try XCTUnwrap(WebContextParser.parse("edge://newtab/"))
        XCTAssertEqual(edge.ruleID, "web|edge://newtab|/")
        XCTAssertEqual(edge.displayTitle, "Edge · New Tab")
        XCTAssertEqual(edge.compactName, "New Tab")

        let brave = try XCTUnwrap(WebContextParser.parse("brave://newtab/"))
        XCTAssertEqual(brave.displayTitle, "Brave · New Tab")

        let firefox = try XCTUnwrap(WebContextParser.parse("about:newtab"))
        XCTAssertEqual(firefox.host, "about:newtab")
        XCTAssertEqual(firefox.route, "/")
        XCTAssertEqual(firefox.ruleID, "web|about:newtab|/")
        XCTAssertEqual(firefox.displayTitle, "Firefox · New Tab")
        XCTAssertEqual(firefox.kind, .browserInternal)

        let chromeSearch = try XCTUnwrap(WebContextParser.parse("chrome-search://local-ntp/local-ntp.html"))
        XCTAssertEqual(chromeSearch.compactName, "New Tab")
        XCTAssertEqual(chromeSearch.host, "chrome-search://local-ntp")
        XCTAssertEqual(chromeSearch.route, "/local-ntp.html")
    }

    func testAcceptsMatchesParserSupport() {
        XCTAssertTrue(WebContextParser.accepts(url: URL(string: "https://example.com/")!))
        XCTAssertTrue(WebContextParser.accepts(url: URL(string: "chrome://newtab/")!))
        XCTAssertTrue(WebContextParser.accepts(url: URL(string: "about:newtab")!))
        XCTAssertFalse(WebContextParser.accepts(url: URL(string: "about:blank")!))
        XCTAssertFalse(WebContextParser.accepts(url: URL(string: "file:///tmp/test.html")!))
        XCTAssertFalse(WebContextParser.accepts(url: URL(string: "chrome://")!))
    }

    func testHTTPAndPortAreAccepted() throws {
        let web = try XCTUnwrap(WebContextParser.parse("http://example.com:8080/Status/"))
        XCTAssertEqual(web.host, "example.com")
        XCTAssertEqual(web.route, "/Status")
        XCTAssertEqual(web.rawURL, "http://example.com:8080/Status/")
    }

    func testNormalizePath() {
        XCTAssertEqual(WebContextParser.normalizePath(""), "/")
        XCTAssertEqual(WebContextParser.normalizePath("/"), "/")
        XCTAssertEqual(WebContextParser.normalizePath("a//b/"), "/a/b")
        XCTAssertEqual(WebContextParser.normalizePath("///"), "/")
    }
}
