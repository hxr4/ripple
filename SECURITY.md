# Security and privacy

Use [private vulnerability reporting](https://github.com/hxr4/ripple/security/advisories/new) for security issues. Include the version, macOS version, relevant settings, expected result and minimal reproduction with fabricated data. Never send real credentials, clipboard contents, private screenshots, access tokens or unredacted logs. Please avoid disclosing a vulnerability in a public issue.

## Versions

Use 3.4 or newer for the privacy controls described in [PRIVACY.md](PRIVACY.md). Ripple 3.0 automatically collected clipboard content and could retain unmarked secrets or OCR output. Quit older copies to discard their session history before upgrading.

## Security boundaries

- Turning Privacy Mode off allows likely secrets into history for the selected duration. In 3.4.1 the interval is limited to 5, 15, 30 or 60 minutes. Lock, sleep, session deactivation, shielding or quit end it early. Re-enabling filtering does not purge earlier clips.
- Temporary pins survive sleep. Permanent pins persist in an encrypted file under Application Support. The Keychain protects the catalog. In 3.4.1, repeat checks also require a separate device-bound key. Each payload requires a device-bound Secure Enclave key restricted to the current biometric enrollment. Avoid pinning credentials, and remove sensitive entries before sharing a session.

- Local filtering reduces accidental retention. It cannot identify arbitrary secrets. Disable automatic text history for manual collection only. History payloads are encrypted in process memory, with keys held by that same process.
- A clipboard manager is not a password vault. Anyone with access to the unlocked session may view the picker. The system clipboard and independent clipboard histories are outside Ripple’s control.
- Protected paste requires Accessibility and defaults to fresh Touch ID. Optional text sessions allow any user of the unlocked Mac to paste any permanent text pin. Keep Every paste for sensitive environments. Verify the destination before authenticating. Use a dedicated password manager for credentials.
- Release packages are ad hoc signed at the app level and are not notarized. Checksums detect corruption. They cannot authenticate a publisher if the release account is compromised.
- Read the [3.4 review and residual risks](docs/privacy-review.md) for test coverage and deployment considerations.
