import Foundation

public enum UpdateClient {
    public static func due(lastAttempt: Date?, now: Date = Date()) -> Bool {
        guard let lastAttempt else { return true }
        return now < lastAttempt || now.timeIntervalSince(lastAttempt) >= 86_400
    }

    public static func check(installed: AppVersion) async throws -> Release? {
        let data = try await fetch(Release.feed, limit: Release.maxFeed)
        return try Release.available(in: data, installed: installed)
    }

    public static func download(_ release: Release) async throws -> Data {
        try await fetch(release.download, limit: Release.maxArchive)
    }

    static func allows(_ url: URL) -> Bool {
        let hosts = ["github.com", "release-assets.githubusercontent.com", "objects.githubusercontent.com"]
        return url.scheme == "https" && hosts.contains(url.host ?? "") &&
            url.user == nil && url.password == nil && (url.port == nil || url.port == 443)
    }

    private final class Redirects: NSObject, URLSessionTaskDelegate {
        func urlSession(
            _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
            newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void
        ) {
            completionHandler(request.url.map(UpdateClient.allows) == true ? request : nil)
        }
    }

    private static func fetch(_ url: URL, limit: Int) async throws -> Data {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCredentialStorage = nil
        config.urlCache = nil
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 120
        let session = URLSession(configuration: config, delegate: Redirects(), delegateQueue: nil)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(from: url)
        guard let http = response as? HTTPURLResponse else { throw UpdateError.network }
        if http.statusCode == 404, url == Release.feed { throw UpdateError.noRelease }
        guard http.statusCode == 200, http.expectedContentLength <= Int64(limit) else {
            throw UpdateError.network
        }
        var data = Data()
        for try await byte in bytes {
            guard data.count < limit else { throw UpdateError.network }
            data.append(byte)
        }
        return data
    }
}
