import AppUpdates
import CryptoKit
import Foundation
import Security

// Only this release tool accesses the signing key. No secret enters the app or the repository.
enum SigningKey {
    static let service = "local.akhiltaneja.scrollanchor.release"
    static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service, kSecAttrAccount as String: "Ed25519"]
    }

    static func load(create: Bool) throws -> Curve25519.Signing.PrivateKey {
        var request = query
        request[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        if status == errSecSuccess, let data = result as? Data {
            return try Curve25519.Signing.PrivateKey(rawRepresentation: data)
        }
        guard status == errSecItemNotFound, create else {
            throw NSError(domain: NSOSStatusErrorDomain, code: Int(status))
        }
        let key = Curve25519.Signing.PrivateKey()
        var entry = query
        entry[kSecAttrLabel as String] = "ScrollAnchor release signing"
        entry[kSecValueData as String] = key.rawRepresentation
        let added = SecItemAdd(entry as CFDictionary, nil)
        guard added == errSecSuccess else { throw NSError(domain: NSOSStatusErrorDomain, code: Int(added)) }
        return key
    }
}

do {
    let args = Array(CommandLine.arguments.dropFirst())
    if args == ["init"] {
        print(try SigningKey.load(create: true).publicKey.rawRepresentation.base64EncodedString())
    } else if args.count == 5, args[0] == "sign" {
        let app = try AppVersion(at: URL(fileURLWithPath: args[1]))
        let manifest = try Release.signedManifest(
            app: app, archive: Data(contentsOf: URL(fileURLWithPath: args[2])),
            notes: String(contentsOfFile: args[3], encoding: .utf8),
            signingKey: SigningKey.load(create: false)
        )
        try manifest.write(to: URL(fileURLWithPath: args[4]), options: .atomic)
    } else {
        print("Usage: ScrollAnchorRelease init | sign APP ZIP NOTES MANIFEST")
        exit(2)
    }
} catch {
    FileHandle.standardError.write(Data("Release signing failed: \(error.localizedDescription)\n".utf8))
    exit(1)
}
