import Darwin
import Foundation
import Security

extension Release {
    /// Work on a private staging directory on the destination volume. Until the
    /// atomic exchange succeeds, nothing touches the running bundle.
    public func install(
        archive: Data, at app: URL,
        canReplace: @MainActor @Sendable () -> Bool,
        launch: @MainActor @Sendable (URL) async throws -> Void
    ) async throws {
        try verify(archive)
        let files = FileManager.default
        guard app.isFileURL, app.pathExtension == "app",
              try app.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false,
              !app.path.contains("/AppTranslocation/") else { throw UpdateError.location }
        let stage = app.deletingLastPathComponent()
            .appendingPathComponent(".ScrollAnchor-update-\(UUID().uuidString)", isDirectory: true)
        do {
            try files.createDirectory(at: stage, withIntermediateDirectories: false,
                                      attributes: [.posixPermissions: 0o700])
        } catch { throw UpdateError.location }
        var preserveBackup = false
        defer { if !preserveBackup { try? files.removeItem(at: stage) } }

        let zip = stage.appendingPathComponent("verified.zip")
        try archive.write(to: zip, options: .withoutOverwriting)
        let unpack = Process()
        unpack.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        unpack.arguments = ["-x", "-k", zip.path, stage.path]
        try unpack.run()
        unpack.waitUntilExit()
        guard unpack.terminationStatus == 0 else { throw UpdateError.extraction }

        let replacement = stage.appendingPathComponent("ScrollAnchor.app", isDirectory: true)
        guard try replacement.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false
        else { throw UpdateError.identity }
        let candidate = try AppVersion(at: replacement)
        guard candidate.build == build, candidate.version == version, candidate.key == installed.key else {
            throw UpdateError.identity
        }
        try Self.validateSignatures(original: app, replacement: replacement)
        try Task.checkCancellation()
        guard try AppVersion(at: app) == installed else { throw UpdateError.changed }
        guard await canReplace() else { throw CancellationError() }
        try Self.exchange(app, replacement)
        do {
            try await launch(app)
        } catch {
            do { try Self.exchange(app, replacement) }
            catch {
                preserveBackup = true
                throw UpdateError.rollback
            }
            throw error
        }
    }

    private static func exchange(_ app: URL, _ replacement: URL) throws {
        guard renameatx_np(AT_FDCWD, app.path, AT_FDCWD, replacement.path, UInt32(RENAME_SWAP)) == 0
        else { throw UpdateError.location }
    }

    private static func validateSignatures(original: URL, replacement: URL) throws {
        var current: SecStaticCode?
        var next: SecStaticCode?
        var details: CFDictionary?
        let strict = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures)
        guard SecStaticCodeCreateWithPath(original as CFURL, [], &current) == errSecSuccess, let current,
              SecStaticCodeCheckValidity(current, strict, nil) == errSecSuccess,
              SecCodeCopySigningInformation(current, SecCSFlags(rawValue: kSecCSSigningInformation), &details) == errSecSuccess,
              let info = details as? [String: Any],
              SecStaticCodeCreateWithPath(replacement as CFURL, [], &next) == errSecSuccess, let next
        else { throw UpdateError.identity }
        // Ad-hoc builds have a different designated requirement at every build.
        // Certificate-signed builds must also satisfy the original signing requirement.
        var requirement: SecRequirement?
        if info[kSecCodeInfoCertificates as String] != nil || info[kSecCodeInfoTeamIdentifier as String] != nil {
            guard SecCodeCopyDesignatedRequirement(current, [], &requirement) == errSecSuccess,
                  requirement != nil else { throw UpdateError.identity }
        }
        guard SecStaticCodeCheckValidity(next, strict, requirement) == errSecSuccess else {
            throw UpdateError.identity
        }
    }
}
