# Publishing a ScrollAnchor update

The native updater follows this repository’s latest **stable** GitHub Release. It downloads [ScrollAnchor.json](https://github.com/akhiltaneja/ScrollAnchor/releases/latest/download/ScrollAnchor.json), verifies its Ed25519 signature, then uses the signed version to locate `vX.Y.Z/ScrollAnchor.zip`. A missing manifest produces “No published update feed yet.”

## Signing identity

The publishing Mac stores an Ed25519 key in the login Keychain under **ScrollAnchor release signing**. Only the release tool requests this key. Protect the Keychain and maintain a secure backup. A new key cannot update existing installations that trust the old one. Never commit private key material.

For the initial setup of a **separate distribution**, change both GitHub URLs in `Sources/AppUpdates/Release.swift`, choose a distinct Keychain service in the release tool, then run the following command once on the release Mac.

```sh
swift run -c release ScrollAnchorRelease init
```

Store the printed public key in `ScrollAnchorUpdateKey` in `scripts/Info.plist`. The command reuses an existing key in the selected Keychain service. Packaging fails if the app’s embedded key doesn’t match.

Apple code signing and the update signature serve different purposes. The local build defaults to ad-hoc signing. For public distribution, set `SCROLLANCHOR_IDENTITY` to your Developer ID Application identity for the build, then notarize and staple the app before packaging. Test Gatekeeper and Accessibility on a separate Mac. Apple documents [notarization for macOS software](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution). macOS may require Accessibility approval again for ad-hoc builds.

## Prepare a release

1. Increase both `CFBundleShortVersionString` (three numeric components) and `CFBundleVersion` (a positive integer). Keep the bundle ID, update public key and signing identity consistent.
2. Write plain-text notes under `docs/releases/` (up to 8 KiB). Test the new build. Use a separate output directory to leave your running copy intact.

```sh
./scripts/test.sh
SCROLLANCHOR_OUTPUT="$PWD/dist/Updates" ./scripts/build-app.sh
# For a public build, finish notarization and stapling before packaging.
./scripts/package-release.sh dist/Updates/ScrollAnchor.app docs/releases/0.4.0.txt
```

3. Replace the example notes filename with the new version. The script places both assets under `dist/releases/vX.Y.Z/`. It won’t overwrite an existing release directory. A rebuilt signing tool may prompt for Keychain access. To reuse a previously built trusted signer, set `SCROLLANCHOR_SIGNER` to its absolute path.
4. Review and push the exact source commit. Create a draft GitHub Release tagged `vX.Y.Z` on that commit. Attach **ScrollAnchor.zip** and **ScrollAnchor.json** without renaming or modifying them. Use the plain-text notes for the release description. Publish both assets together and mark this as the latest stable release.
5. Check for updates from an older updater-enabled copy. Confirm the notes and build number, install, then verify settings, Accessibility and mouse input after restart. Recheck to confirm the same version is ignored.

## Recovery

A failed download or verification leaves the running copy untouched. Before extraction, the updater compares the ZIP’s SHA-256 digest to the signed manifest. It checks both app signatures, bundle metadata, system version and, for certificate-signed builds, the installed app’s designated requirement. Installation uses an atomic directory exchange in the same parent folder. If macOS reports a launch failure, the updater exchanges the bundles back. A failure after successful launch, including a new Accessibility prompt, does not trigger rollback.

If the exchange cannot be reversed, the original stays in a hidden `.ScrollAnchor-update-*` folder next to the app. Quit the app before restoring the original. To correct a bad public release, publish a fixed release with higher version and build numbers.
