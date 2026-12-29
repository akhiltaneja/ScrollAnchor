import CryptoKit
import Foundation
import Testing
@testable import AppUpdates

struct AppUpdatesTests {
    let key = Curve25519.Signing.PrivateKey()
    let zip = Data("a test archive".utf8)

    func info(_ version: String = "0.4.0", _ build: Int = 8) throws -> AppVersion {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: path) }
        try FileManager.default.createDirectory(at: path.appendingPathComponent("Contents"), withIntermediateDirectories: true)
        let data = try PropertyListSerialization.data(fromPropertyList: [
            "CFBundleIdentifier": AppVersion.identifier, "CFBundleExecutable": "ScrollAnchor",
            "CFBundleVersion": String(build), "CFBundleShortVersionString": version,
            "ScrollAnchorUpdateKey": key.publicKey.rawRepresentation.base64EncodedString()
        ], format: .xml, options: 0)
        try data.write(to: path.appendingPathComponent("Contents/Info.plist"))
        return try AppVersion(at: path)
    }

    func manifest(_ version: String = "0.5.0", _ build: Int = 9) throws -> Data {
        try Release.signedManifest(app: info(version, build), archive: zip, notes: "Faster scrolling", signingKey: key)
    }

    @Test func newerSignedVersionWithNotes() throws {
        let update = try #require(try Release.available(in: manifest("0.10.0", 15), installed: info()))
        #expect(update.notes == "Faster scrolling")
        #expect(update.download.absoluteString == "https://github.com/akhiltaneja/ScrollAnchor/releases/download/v0.10.0/ScrollAnchor.zip")
        try update.verify(zip)
        #expect(throws: UpdateError.archive) { try update.verify(zip + Data([0])) }
    }

    @Test func refusesReplayAndDowngrade() throws {
        for (version, build) in [("0.4.0", 8), ("0.3.9", 10), ("1.0.0", 8), ("1.0.1", 7)] {
            #expect(try Release.available(in: manifest(version, build), installed: info()) == nil)
        }
    }

    @Test func rejectsDifferentSignerAndChangedManifest() throws {
        let valid = try manifest()
        let other = try AppUpdatesTests().info()
        #expect(throws: UpdateError.signature) { try Release.available(in: valid, installed: other) }
        var object = try #require(JSONSerialization.jsonObject(with: valid) as? [String: String])
        object["payload"] = Data("different".utf8).base64EncodedString()
        let tampered = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: UpdateError.signature) { try Release.available(in: tampered, installed: info()) }
        #expect(throws: UpdateError.signature) { try Release.available(in: Data(), installed: info()) }
    }

    @Test func rejectsNonCanonicalVersions() {
        for bad in ["1.0", "01.0.0", "-1.2.3", "1.2.3/other", "0.4.2-rc1", "1.2..3"] {
            #expect(AppVersion.components(bad) == nil)
        }
    }

    @Test func blocksUnrelatedRedirects() {
        #expect(UpdateClient.allows(Release.feed))
        #expect(UpdateClient.allows(URL(string: "https://release-assets.githubusercontent.com/data")!))
        for bad in ["http://github.com/data", "https://github.com.example.com/file", "file:///tmp/test",
                    "https://username@github.com/path", "https://github.com:1234/file"] {
            #expect(!UpdateClient.allows(URL(string: bad)!))
        }
    }

    @Test func dailyChecksSurviveRelaunchAndClockChanges() {
        let now = Date()
        #expect(UpdateClient.due(lastAttempt: nil, now: now))
        #expect(!UpdateClient.due(lastAttempt: now.addingTimeInterval(-86_399), now: now))
        #expect(UpdateClient.due(lastAttempt: now.addingTimeInterval(-86_400), now: now))
        #expect(UpdateClient.due(lastAttempt: now.addingTimeInterval(60), now: now))
    }
}
