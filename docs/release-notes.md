## Ripple 3.4.0 · Touch ID for permanent pins

Right-click a clip and choose **Permanent Pin**. Focus a compatible text field, press **Control–1** for the first slot and authenticate. The original system clipboard stays available for regular **⌘V**. Slots 1–9 have global shortcuts when available. Open **⌥V → Pinned** for the rest.

- Each permanent payload has a device-bound Secure Enclave key. The picker shows only the slot and optional name. Changing enrolled fingerprints can make pins unrecoverable. Keep originals elsewhere.
- Rename clips with **⌘R**, search by partial matches and select a history lifetime in the menu bar. Temporary and permanent pins share a 20 MiB allowance within 80 total entries.
- Right-click ordinary text for JSON formatting or minification, Base64, URL component conversion, trimming and case changes.
- Enable **Screen Shield** before sharing. It closes the picker and blocks shortcuts. Capture detection is incomplete and cannot hide content in other apps.

### Upgrade and compatibility

Quit the old app first. Session clips and temporary pins will be lost. To convert a 3.3 pin file, use **Upgrade Permanent Pins** after verifying you have originals. Previous versions cannot read the new file. Locking requires Touch ID enrollment. Protected text requires Accessibility and a field that supports direct insertion. Images briefly use the local system clipboard.

Apple silicon, macOS 14+. The app is ad hoc signed with hardened runtime. The installer is unsigned. Neither download is notarized. Gatekeeper may block the app and Accessibility may require reapproval. Verify both downloads with `shasum -a 256 -c SHA256SUMS`. See the [guide](https://github.com/hxr4/ripple/blob/v3.4.0/docs/guide.md) and [privacy policy](https://github.com/hxr4/ripple/blob/v3.4.0/PRIVACY.md).
