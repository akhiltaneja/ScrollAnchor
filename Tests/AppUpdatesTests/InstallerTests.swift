import AppUpdates
import CryptoKit
import Foundation
import Testing

/// Exercise real macOS code signing, ZIP extraction and atomic replacement in a
/// temporary directory. Nothing is downloaded or installed in Applications.
struct InstallerTests {
    private enum Failure: Error { case command, launch }

    private func run(_ command: String, _ args: [String]) throws {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: command)
        task.arguments = args
        try task.run()
        task.waitUntilExit()
        guard task.terminationStatus == 0 else { throw Failure.command }
    }

    @Test func installRollsBackOnLaunchErrorAndCanRetry() async throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent("ScrollAnchor test \(UUID().uuidString)")
        try files.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: root) }
        let key = Curve25519.Signing.PrivateKey()
        let source = root.appendingPathComponent("main.swift")
        try Data("print(1)".utf8).write(to: source)
        let binary = root.appendingPathComponent("fixture")
        try run("/usr/bin/xcrun", ["swiftc", source.path, "-o", binary.path])

        func makeBundle(_ build: Int) throws -> URL {
            let app = root.appendingPathComponent("\(build)/ScrollAnchor.app")
            let directory = app.appendingPathComponent("Contents/MacOS")
            try files.createDirectory(at: directory, withIntermediateDirectories: true)
            try files.copyItem(at: binary, to: directory.appendingPathComponent("ScrollAnchor"))
            let data = try PropertyListSerialization.data(fromPropertyList: [
                "CFBundleIdentifier": AppVersion.identifier, "CFBundleExecutable": "ScrollAnchor",
                "CFBundleVersion": String(build), "CFBundleShortVersionString": "0.4.\(build)",
                "CFBundlePackageType": "APPL", "ScrollAnchorUpdateKey": key.publicKey.rawRepresentation.base64EncodedString()
            ], format: .xml, options: 0)
            try data.write(to: app.appendingPathComponent("Contents/Info.plist"))
            try run("/usr/bin/codesign", ["--force", "--sign", "-", app.path])
            return app
        }

        let old = try makeBundle(1)
        let new = try makeBundle(2)
        let zip = root.appendingPathComponent("ScrollAnchor.zip")
        try run("/usr/bin/ditto", ["-c", "-k", "--keepParent", "--norsrc", new.path, zip.path])
        let archive = try Data(contentsOf: zip)
        let manifest = try Release.signedManifest(app: AppVersion(at: new), archive: archive, notes: "test", signingKey: key)
        let update = try #require(try Release.available(in: manifest, installed: AppVersion(at: old)))

        do {
            try await update.install(archive: archive, at: old, canReplace: { false }) { _ in
                Issue.record("Launched despite cancellation")
            }
            Issue.record("Did not cancel")
        } catch is CancellationError {}
        #expect(try AppVersion(at: old).build == 1)

        do {
            try await update.install(archive: archive, at: old, canReplace: { true }) { url in
                #expect(try AppVersion(at: url).build == 2)
                throw Failure.launch
            }
            Issue.record("Expected launch error")
        } catch Failure.launch {}
        #expect(try AppVersion(at: old).build == 1)
        try await update.install(archive: archive, at: old, canReplace: { true }) { url in
            #expect(url == old)
        }
        #expect(try AppVersion(at: old).build == 2)
        #expect(try files.contentsOfDirectory(atPath: old.deletingLastPathComponent().path) == ["ScrollAnchor.app"])
    }
}
