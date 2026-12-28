## Ripple 3.2.0 · Automatic text history

**Filtered automatic text capture is on by default**, including when you upgrade from 3.1. Copy text with ⌘C and search with ⌥V. Skipping a likely credential affects only history. Your normal ⌘V still pastes the system clipboard.

- Uncheck **Automatically Save Filtered Text** for manual mode. Both the capture preference and pause state persist across launches and sleep.
- CryptoKit encrypts history payloads in memory. The picker releases its decrypted list when it closes. Keys live in the same process, so this cannot protect a compromised Mac.
- Clips and pins expire after an hour and clear on sleep, session deactivation or quit. Capture skips items already on the clipboard at launch or resume.
- Images and rich formatting still require explicit saves. Filters can miss secrets, so pause history for sensitive work.

[Privacy policy](https://github.com/hxr4/ripple/blob/v3.2.0/PRIVACY.md) · [Privacy review](https://github.com/hxr4/ripple/blob/v3.2.0/docs/privacy-review.md)

Quit the old app before updating. Use **Ripple-3.2-arm64.pkg** or unzip **Ripple-3.2-arm64.zip** into Applications. Requires Apple silicon and macOS 14 or later. The app is ad hoc signed, the installer is unsigned and neither download is notarized. Gatekeeper may block these files. Accessibility may require renewed approval. SHA256SUMS is included.
