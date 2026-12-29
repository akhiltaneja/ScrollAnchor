import Foundation
import CryptoKit

public enum UpdateError: String, LocalizedError {
    case signature = "Couldn’t verify the release signature."
    case invalid = "Invalid ScrollAnchor release details."
    case archive = "The download doesn’t match the signed release."
    case incompatible = "This update requires a newer version of macOS."
    case identity = "The app’s code signature or identity didn’t match."
    case extraction = "Couldn’t unpack the verified update."
    case location = "Can’t replace this copy. Move ScrollAnchor to a writable Applications folder."
    case network = "Couldn’t download the update from GitHub."
    case noRelease = "No published update feed yet."
    case changed = "The installed app changed. Reopen it before updating."
    case rollback = "Couldn’t restore the previous app. Check the hidden .ScrollAnchor-update folder beside the app."

    public var errorDescription: String? { rawValue }
}

/// Read the actual plist on disk. Bundle caches metadata by path across a bundle swap.
public struct AppVersion: Equatable, Sendable {
    public static let identifier = "local.akhiltaneja.scrollanchor"
    public let version: String
    public let build: Int
    public let key: Data

    public init(at app: URL) throws {
        let data = try Data(contentsOf: app.appendingPathComponent("Contents/Info.plist"))
        guard let plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              plist["CFBundleIdentifier"] as? String == Self.identifier,
              plist["CFBundleExecutable"] as? String == "ScrollAnchor",
              let version = plist["CFBundleShortVersionString"] as? String,
              Self.components(version) != nil,
              let number = plist["CFBundleVersion"] as? String, let build = Int(number), build > 0,
              let encoded = plist["ScrollAnchorUpdateKey"] as? String,
              let key = Data(base64Encoded: encoded), key.count == 32 else { throw UpdateError.invalid }
        if let minimum = plist["LSMinimumSystemVersion"] as? String {
            let strings = minimum.split(separator: ".", omittingEmptySubsequences: false)
            let parts = strings.compactMap { Int($0) }
            guard (1...3).contains(parts.count), parts.count == strings.count,
                  parts.allSatisfy({ $0 >= 0 }) else { throw UpdateError.invalid }
            let padded = parts + [0, 0]
            guard ProcessInfo.processInfo.isOperatingSystemAtLeast(.init(
                majorVersion: padded[0], minorVersion: padded[1], patchVersion: padded[2]
            )) else { throw UpdateError.incompatible }
        }
        self.version = version
        self.build = build
        self.key = key
    }

    static func components(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        let values = parts.compactMap { Int($0) }
        guard parts.count == 3, values.count == 3, values.allSatisfy({ $0 >= 0 }),
              values.map(String.init).joined(separator: ".") == version else { return nil }
        return values
    }
}

public struct Release: Sendable {
    public static let feed = URL(string: "https://github.com/akhiltaneja/ScrollAnchor/releases/latest/download/ScrollAnchor.json")!
    public static let maxArchive = 32 * 1024 * 1024
    public static let maxFeed = 64 * 1024

    private struct Envelope: Codable {
        let payload: Data
        let signature: Data
    }

    private struct Payload: Codable, Sendable {
        let identifier: String
        let version: String
        let build: Int
        let digest: Data
        let notes: String
    }

    private let payload: Payload
    let installed: AppVersion
    public var version: String { payload.version }
    public var build: Int { payload.build }
    public var notes: String { payload.notes }
    public var download: URL {
        // Only canonical, signed numeric versions can reach this URL.
        URL(string: "https://github.com/akhiltaneja/ScrollAnchor/releases/download/v\(version)/ScrollAnchor.zip")!
    }

    public static func signedManifest(
        app: AppVersion, archive: Data, notes: String, signingKey: Curve25519.Signing.PrivateKey
    ) throws -> Data {
        guard signingKey.publicKey.rawRepresentation == app.key else { throw UpdateError.signature }
        guard !archive.isEmpty, archive.count <= maxArchive, notes.utf8.count <= 8192 else {
            throw UpdateError.invalid
        }
        let payload = try JSONEncoder().encode(Payload(
            identifier: AppVersion.identifier, version: app.version, build: app.build,
            digest: Data(SHA256.hash(data: archive)), notes: notes
        ))
        return try JSONEncoder().encode(Envelope(payload: payload, signature: signingKey.signature(for: payload)))
    }

    /// Authenticate the original bytes before parsing versions, displaying notes or downloading.
    public static func available(in data: Data, installed: AppVersion) throws -> Release? {
        guard data.count <= maxFeed, let envelope = try? JSONDecoder().decode(Envelope.self, from: data),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: installed.key),
              key.isValidSignature(envelope.signature, for: envelope.payload) else { throw UpdateError.signature }
        guard let item = try? JSONDecoder().decode(Payload.self, from: envelope.payload),
              item.identifier == AppVersion.identifier, item.build > 0, item.digest.count == 32,
              item.notes.utf8.count <= 8192, let candidate = AppVersion.components(item.version),
              let current = AppVersion.components(installed.version) else { throw UpdateError.invalid }
        guard item.build > installed.build, current.lexicographicallyPrecedes(candidate) else { return nil }
        return Release(payload: item, installed: installed)
    }

    func verify(_ archive: Data) throws {
        guard !archive.isEmpty, archive.count <= Self.maxArchive,
              Data(SHA256.hash(data: archive)) == payload.digest else { throw UpdateError.archive }
    }
}
