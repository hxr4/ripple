## Ripple 3.4.1 · Build 12

**Hardware testing required before publication.** This is a one-way upgrade for permanent pins. Use an isolated test account and synthetic data. Keep originals outside Ripple. Do not test the migration on your only copy.

### Changes

- Narrower secret filtering for developer commands, paths and identifiers. Filters are heuristic. A credential shaped like a Git hash or a normal identifier can still slip through.
- Device-bound checks for repeat copies of permanent pins, including short text. Earlier files and backups retain their previous protection.
- Privacy Mode exceptions now expire after 5, 15, 30 or 60 minutes. A saved unlimited interval becomes 15 minutes. Touch ID session preferences are separate.
- Explicit notices for history clearing and the 64 KB text limit. A manual **Check for Updates** action opens GitHub releases.

### Upgrade and hardware checks

1. In an isolated test account running 3.4.0, create a fake short text pin and a second pin with a harmless name. Record their slot numbers. Quit Ripple. Session history and temporary pins will be lost.
2. Install build 12. Check that capture stays paused before the upgrade. Cancel **Upgrade Permanent Pins** once, then retry with Touch ID. Confirm the same slots and names. Older builds cannot read the upgraded catalog.
3. After relaunch, temporarily turn Privacy Mode off. Check that an exact repeat of the fake short pin stays out of history and a different test value is collected. Restore Privacy Mode and delete the test history when done.
4. Allow Accessibility if needed. In a compatible field verify a protected paste with Touch ID, ordinary ⌘V, canceled authorization and lock or sleep during authorization. Check the retention menu, oversized-item warning and manual update link.

Requires Apple silicon and macOS 14 or later. Protected pins require enrolled Touch ID. The app is ad hoc signed. The installer is unsigned and neither download is notarized. Gatekeeper may block installation. Download the package, ZIP and checksum file together and run `shasum -a 256 -c SHA256SUMS` to check file integrity.
