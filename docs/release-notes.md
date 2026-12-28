## Ripple 3.1.0 · Privacy update

**Upgrade from 3.0** to prevent automatic capture of unmarked copies by default. Quit the old build before replacing it. That clears its in-memory clips and pins. The macOS clipboard, Spotlight history and files are separate.

### What changes

- **⌥V, then ⌘S** saves the current text or image. **⇧⌘S** also retains supported rich formatting from trusted sources.
- **Automatically Save Filtered Text** is optional in the menu bar. It screens new plain-text copies for common credentials, PINs and password-manager signals. It resets on sleep, session deactivation or quit.
- Clips and pins expire after an hour, checked periodically. Screenshot and OCR output no longer goes straight into history.
- Read the [privacy policy](https://github.com/hxr4/ripple/blob/v3.1.0/PRIVACY.md) and [review](https://github.com/hxr4/ripple/blob/v3.1.0/docs/privacy-review.md).

Filters can miss ordinary passwords, unrecognized keys and secrets in images or encoded formatting. Avoid saving sensitive material. The app does not clear other clipboard histories.

### Downloads

Use **Ripple-3.1-arm64.pkg** for the installer or **Ripple-3.1-arm64.zip** to drag Ripple into Applications. Requires Apple silicon and macOS 14 or later. The app is ad hoc signed, the installer is unsigned and neither download is notarized. Gatekeeper may block these files. SHA256SUMS is attached. Updating may require renewing Accessibility permission for automatic paste.
