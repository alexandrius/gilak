import Foundation

struct GitHubUpdateChecker {
    private static let latestReleaseURL = URL(string: "https://github.com/alexandrius/gilak/releases/latest")!
    private static let releasePath = ["alexandrius", "gilak", "releases", "tag"]

    struct Update: Equatable {
        let version: String
        let releaseURL: URL
    }

    private enum CheckError: Error {
        case invalidVersion
        case invalidResponse
    }

    private let session: URLSession

    init(session: URLSession = URLSession(configuration: .ephemeral)) {
        self.session = session
    }

    func newerRelease(than installedVersion: String) async throws -> Update? {
        guard let installed = Self.versionComponents(installedVersion) else { throw CheckError.invalidVersion }
        var request = URLRequest(url: Self.latestReleaseURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.httpMethod = "HEAD"
        request.setValue("Gilak", forHTTPHeaderField: "User-Agent")

        let (_, response) = try await session.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let url = response.url, url.scheme == "https", url.host == "github.com",
              Array(url.pathComponents.dropFirst().dropLast()) == Self.releasePath else {
            throw CheckError.invalidResponse
        }

        guard let latest = Self.versionComponents(url.lastPathComponent) else { throw CheckError.invalidVersion }
        guard installed.lexicographicallyPrecedes(latest) else { return nil }

        return Update(
            version: latest.map(String.init).joined(separator: "."),
            releaseURL: url
        )
    }

    private static func versionComponents(_ version: String) -> [Int]? {
        let digits = version.hasPrefix("v") ? version.dropFirst() : version[...]
        let parts = digits.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { return nil }

        let numbers = parts.compactMap { part -> Int? in
            guard !part.isEmpty, part.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
            return Int(part)
        }
        guard numbers.count == parts.count else { return nil }
        return numbers + Array(repeating: 0, count: 3 - numbers.count)
    }
}

enum UpdateStatus: Equatable {
    case idle
    case checking
    case upToDate
    case available(GitHubUpdateChecker.Update)
    case failed

    var detail: String {
        switch self {
        case .idle: return "Check GitHub Releases for a newer build."
        case .checking: return "Checking GitHub Releases…"
        case .upToDate: return "You’re up to date."
        case .available(let update): return "Gilak \(update.version) is available."
        case .failed: return "Couldn’t check GitHub for updates. Try again in a moment."
        }
    }
}
