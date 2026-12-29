# Changelog

## 3.4.0 • build 11 patch

- Added configurable Privacy Mode restoration, including a no-timer option.
- Added optional Touch ID sessions for text pins, an immediate lock action and tests for expiration and revocation. Every paste remains the default.

## 3.4.0 — 2026-12-29

- Protected direct entry and repeat copies across restarts. Verified device access before replacing legacy pin files.
- Added opt-in exclusions, contextual filters, pin confirmations and opt-in protected image delivery. Screen Shield now pauses collection.
- Cached search results, reused image thumbnails and separated developer output checks from automatic history filtering.

- Added per-pin Secure Enclave protection, explicit Touch ID migration, direct protected text insertion and stable Control-number shortcuts.
- Added Screen Shield, names, fuzzy search, retention choices and offline developer tools.
- Enabled hardened runtime and added tests for encrypted storage, migration, tampering and slot stability.

## 3.3.0 — 2026-12-29

- Added a Privacy Mode shield and menu switch. Turning filtering off permits sensitive text for up to 15 minutes.
- Added Temporary Pin and Permanent Pin to the right-click menu. Pins survive sleep. Only permanent pins survive relaunch.
- Encrypted the permanent collection separately using a local macOS Keychain key.
- Updated the bundled policy and added tests for expiry, pin conversion, persistence and storage errors.

## 3.2.0 — 2026-12-28

- Enabled filtered plain-text history by default. Manual and paused settings persist across launches.
- Encrypted in-memory clip payloads using CryptoKit, with fresh keys after clearing history.
- Suspended capture during sleep and session switches and skipped preexisting copies on resume.
- Reduced false positives for email addresses, version strings and common filenames.

## 3.1.0 — 2026-12-28

- Switched to manual capture by default with optional filtered plain-text capture for the current session.
- Added local credential screening, password-manager source checks and rejection of multiple-item copies.
- Required explicit saves for images and rich formatting. Stopped reimporting screenshot and OCR output.
- Added one-hour expiry for all clips, including pins, and cleanup on sleep and session deactivation.
- Included the privacy policy in the app and documented the security review and residual risks.

## 3.0 — 2026-12-28

- Separated the search field from a results panel that adapts to the number of matches.
- Added a Code filter, multiword search, larger previews and on-device text recognition.
- Added rich-text preservation and a plain-text action.
- Checked permission to send paste events directly and kept copy-only mode available.
- Added Swift Package Manager builds, an installer, a ZIP archive and checksums.

## 2.0

- Moved history to ⌥V, leaving ⌘V available for standard paste.
- Added monospaced code previews and a charcoal interface.

## 1.0

- Introduced keyboard navigation, session pins, image history and recent screenshots.
