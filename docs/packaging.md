# Packaging Ripple

Use an Apple silicon Mac with Xcode 26 or later, the macOS 26 SDK or newer, and the standard macOS packaging tools.

Run `./scripts/package.sh` from the repository root. It executes the private clipboard tests, renders the icon, builds an optimized arm64 executable with Swift Package Manager, assembles the app, and verifies its ad hoc signature.

The installer uses a fixed destination of `/Applications/Ripple.app` and has no install scripts. The ZIP contains the app bundle. The script extracts both into temporary directories and compares them against the build before writing SHA-256 checksums. It does not install or launch Ripple.

## Verify a download

Download both assets and SHA256SUMS into a clean folder. In that folder, run `shasum -a 256 -c SHA256SUMS`. Both names should report OK. Checksums detect changes to the downloaded bytes. They do not establish the publisher’s identity.

## Release checklist

1. Update the version and build number in Resources/Info.plist and update CHANGELOG.md.
2. Run `./scripts/package.sh` from a clean checkout. Review the test results and inspect the package payload.
3. Test ⌥V, regular ⌘V, automatic paste, copy-only behavior, preview, and screenshot access on a Mac.
4. Tag the tested commit. Attach the matching package, ZIP, and SHA256SUMS to the GitHub release. State the signing and notarization status clearly.
5. For a future notarized release, sign the application with Developer ID Application and the installer with Developer ID Installer. Notarize, staple, and verify the final artifacts before generating new checksums. Keep signing credentials outside this repository.
