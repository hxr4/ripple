## Ripple 3.3.0 · Privacy Mode and two pin types

Open **⌥V** and right-click a clip or screenshot.

- **Temporary Pin** stays in memory through sleep until Ripple quits.
- **Permanent Pin** survives app and Mac restarts. Only these clips go into an encrypted local file. macOS Keychain holds the separate encryption key.
- **Privacy Mode** starts on. Switch the shield off to allow likely sensitive text into history for 15 minutes. Turn it back on at any time. Sleep, session switches and relaunch restore filtering early.

Turning filtering back on does not erase prior clips. Explicitly concealed copies and recognized password-manager sources stay excluded. Clear History deletes all clips and pins, including the permanent file. Read the [privacy policy](https://github.com/hxr4/ripple/blob/v3.3.0/PRIVACY.md).

Quit the old app before updating. Use **Ripple-3.3-arm64.pkg** or unzip **Ripple-3.3-arm64.zip** into Applications. Requires Apple silicon and macOS 14 or later. The app is ad hoc signed, the installer is unsigned and neither download is notarized. Gatekeeper may block these files. macOS may request renewed Accessibility or Keychain approval after updates. SHA256SUMS is included.
