## Ripple 3.4.0 · Touch ID for permanent pins

Choose **New Secure Pin** to type a private value without copying it, or right-click an existing clip and confirm **Permanent Pin**. Focus a compatible text field, press **Control–1** for the first slot and authenticate. The original system clipboard stays available for regular **⌘V**. Slots 1–9 have global shortcuts when available. Open **⌥V → Pinned** for the rest.

- Exact repeats of pinned values stay out of ordinary history after restart. Added optional app exclusions and filtering for password-bearing commands, authentication headers and verification messages. Normal ⌘C and ⌘V are unchanged.
- Each permanent payload has a device-bound Secure Enclave key. The picker shows only the slot and optional name. Changing enrolled fingerprints can make pins unrecoverable. Keep originals elsewhere.
- Rename clips with **⌘R**, search by partial matches and select a history lifetime in the menu bar. Temporary and permanent pins share a 20 MiB allowance within 80 total entries.
- Right-click ordinary text for JSON formatting or minification, Base64, URL component conversion, trimming and case changes.
- Enable **Screen Shield** before sharing. It closes the picker, pauses collection and blocks shortcuts. Capture detection is incomplete and cannot hide content in other apps.

### Upgrade and compatibility

Quit the old app first. Session clips and temporary pins will be lost. If you have pins from 3.3 or a 3.4 preview, history waits for a one-time conversion. From the menu bar, use **Upgrade Permanent Pins** after verifying you have originals. Previous versions cannot read the new file. Locking requires Touch ID enrollment. Protected text requires Accessibility and a field that supports direct insertion. Protected image transfer is off by default. Enabling it lets images briefly use the local system clipboard.

Apple silicon, macOS 14+. The app is ad hoc signed with hardened runtime. The installer is unsigned. Neither download is notarized. Local Gatekeeper assessment rejected the ad hoc app and unsigned installer and Accessibility may require reapproval. Verify both downloads with `shasum -a 256 -c SHA256SUMS`. See the [guide](https://github.com/hxr4/ripple/blob/v3.4.0/docs/guide.md) and [privacy policy](https://github.com/hxr4/ripple/blob/v3.4.0/PRIVACY.md).
