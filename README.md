<div align="center">

# Ripple

**Paste a pin. Keep your clipboard.**

Save `ripple-user@` in permanent slot 1 and copy `stage.example.com`. In a compatible text field, type `ssh `, press **⌃1** and approve Touch ID. Press **⌘V** to paste the server address. You get `ssh ripple-user@stage.example.com` without copying the address twice.

Native clipboard history for Apple silicon Macs · macOS 14+ · Swift

[Download](https://github.com/hxr4/ripple/releases/latest) · [About](docs/about.md) · [Keyboard shortcuts](docs/guide.md) · [Build from source](#build-from-source) · [Privacy policy](PRIVACY.md) · [Security review](docs/privacy-review.md) · [Changelog](CHANGELOG.md)

</div>

## Install

The download link serves the latest public release. This branch includes changes still in testing. See the [changelog](CHANGELOG.md) for differences.

1. Download the **[latest release](https://github.com/hxr4/ripple/releases/latest)** for Apple silicon. Choose the installer package or unzip the archive and drag Ripple to Applications. Quit an older copy before updating.
2. Open Ripple from Applications. Look for two overlapping squares in the menu bar. Allow clipboard access when prompted and folder access if you want screenshot browsing.
3. Choose **Set Up Automatic Paste** in the menu and grant Accessibility to Ripple if you want Return to paste. For ordinary clips without it, Return copies the item and you can paste with ⌘V.
4. Copy an ordinary note and press **⌥V**. Type to search. Use **↑ ↓** to navigate, **Tab** to change filters, and **Esc** to dismiss.

Choose **Check for Updates** in the menu bar to open GitHub releases in your browser.

**Signing status.** The app is ad hoc signed. The installer is unsigned and neither download is notarized. Gatekeeper may block downloaded builds. You can inspect and build the source below. An update may require granting Accessibility again. See the [setup and troubleshooting guide](docs/guide.md).

<div align="center">

<img src="docs/assets/picker.png" width="636" alt="Ripple showing Privacy on, one temporary pin and one permanent pin">

<sub>Ripple with sample clips and a solid preview background. On macOS 26 and later, Ripple uses Liquid Glass.</sub>

</div>

## Why use Ripple?

Copy a terminal command with **⌘C**. Keep working. When you need the command again, press **⌥V**, type `git`, and hit **Return**. With Accessibility enabled, Ripple pastes it into the app you were using. **⌘V still works as usual.**

Right-click a clip to pin it. Press **⌘R** to rename it. Locked pins show their slot or the name you choose. Use a non-sensitive name.

Each permanent pin has a separate Secure Enclave key. Changing fingerprints or Macs can make pins unreadable. Keep originals in a password manager. Protected text needs Accessibility and a field that accepts direct insertion. Protected image transfers are off by default. Opting in allows brief use of the local clipboard. The original copy can remain in other histories.

Choose **Require Touch ID** in the menu bar. **Every paste** remains the default. For repeated work, choose 5, 15, 30 or 60 minutes or **Until lock or quit**. The first successful Touch ID text paste authorizes all permanent text pins for that session. Anyone using the unlocked Mac can paste them until the session ends. **Lock Pins Now** ends it immediately. Images always require fresh authentication.

**Working with sensitive data?** Use **New Secure Pin** from the menu bar to type a value without copying it. Exact repeats of protected values stay out of history across restarts. **Exclude Apps from History** lets you exclude tools such as Terminal. These controls leave normal ⌘C and ⌘V alone.

**Upgrading a pin catalog?** Choose **Upgrade Permanent Pins** from the menu bar after checking your originals. With existing pins, Ripple waits to collect history until you authorize verification and conversion with Touch ID. Read the [upgrade guide](docs/guide.md) first.

[Compare Ripple with Spotlight, Maccy, Paste, Raycast and CopyLocker](docs/comparison.md).

**Privacy Mode** starts on. Right-click the shield or choose **Restore Privacy Mode** in the menu bar. Pick 5, 15 (default), 30 or 60 minutes. Lock, sleep, switching users, Screen Shield or quitting still end the exception. Explicitly concealed copies and known password-manager sources stay excluded. Restoring privacy only affects future copies. Remove earlier sensitive clips yourself.

Automatic text capture is on by default. If text or a requested formatted representation exceeds 65,536 bytes, Ripple shows **Too large to save (64 KB limit)** and skips the item. The system clipboard is unchanged. Uncheck **Automatically Save Text** in the menu bar for manual mode. Capture and pause preferences persist. ⌘V always uses the system clipboard. Use ⌘S inside Ripple for clipboard images.

If you only need the last thing you copied, ordinary paste is already the fastest option. macOS also has [clipboard history in Spotlight](https://support.apple.com/en-euro/guide/mac-help/mchl40d5b86b/27/mac/27). Apple’s documented flow opens Spotlight with ⌘Space, switches to the clipboard with ⌘4, copies the selected result with ⌘C, and uses ⌘V at the destination. Ripple earns its spot in the menu bar when you do this often.

| When you need to… | What Ripple lets you do |
| --- | --- |
| Paste an earlier copy | Open with **⌥V** and hit **Return**, or choose a visible item with **⌘1–9**. Automatic paste requires Accessibility. |
| Reuse a snippet | Filter for **Code**, search by words or source app, and preview indentation in a monospaced font with **⌘Y**. |
| Quote a web page without its styling | Use **⇧Return** for plain text. Save trusted formatting with **⇧⌘S** first. Regular Return preserves it. |
| Send a screenshot you saved but never copied | Tab to **Screenshots** and choose a recent capture directly from your screenshot folder. |
| Get an error message out of an image | Select the image and press **⇧⌘C**. Apple Vision copies recognized text locally. Check the result before running a command. |
| Keep a few items handy during a task | **⌘P** toggles a temporary pin or unpins the selection. Right-click for both pin types. |
| Find a named pin | **⌘R** renames without changing the paste. Fuzzy search ranks close matches first. |
| Transform text | Right-click → **Developer Tools** for JSON, Base64, URL components, trimming and case conversion. |
| Present your screen | Turn on **Screen Shield** to close the picker, pause collection and block shortcuts. Automatic sharing detection has limits. |

## What stays on your Mac

| Control | What it does |
| --- | --- |
| **Encrypted history** | Apple CryptoKit seals clip content with AES-256-GCM using an in-memory session key. Closing the picker releases the decrypted list. |
| **Automatic text history** | Saves eligible text locally. No automatic images or rich formatting. Enabling or resuming skips the preceding copy. |
| **Credential filtering** | Privacy Mode screens for common API keys, private keys, likely passwords, PINs and authentication headers. Turning it off temporarily allows sensitive text. |
| **Short retention** | Unpinned clips expire after an hour by default. Locking your Mac, system or display sleep, switching users and quitting always clear unpinned history. Temporary pins last until quit. Permanent pins stay on disk until removed. |
| **Your controls** | **⌘Delete** removes an ordinary clip. Right-click to delete a permanent pin. **Clear History** removes all clips and pins. **Pause Clipboard** stops new captures. |

Ripple uses no account, ad tracking or clipboard upload service. Only permanent pins are deliberately written to disk. It holds up to 80 clips in a 40 MiB payload budget. Both pin types share a 20 MiB limit and the 80 slots. Choose 15 minutes, 1, 6 or 24 hours or until sleep or quit for unpinned clips. On-demand OCR and screenshot copies do not automatically enter history.

The system clipboard remains separate. Ripple needs readable content while checking a copy and while the picker is open. Encryption cannot protect against someone controlling the running process or using your unlocked Mac.

**What the filters can miss** — Ordinary passphrases, unrecognized keys and secrets in image pixels or encoded formatting can slip through. False positives are possible too. Only save trusted content. Clearing Ripple leaves the system clipboard, Spotlight history and original screenshots intact.

Read the [privacy policy](PRIVACY.md), [review and GDPR considerations](docs/privacy-review.md) and [exact filter rules](Sources/Ripple/Privacy.swift). These controls support privacy by design. GDPR compliance depends on how the software is used and who processes personal data.

## Build from source

Use an Apple silicon Mac with Xcode 26 or later and the macOS 26 SDK or newer. There are no third-party package dependencies.

```sh
git clone https://github.com/hxr4/ripple.git
cd ripple
./scripts/test.sh
./build.sh
open build/Ripple.app
```

Run `./scripts/package.sh` to test, build, and verify the installer and ZIP in `dist/`. The [packaging guide](docs/packaging.md) covers verification and release steps. The [changelog](CHANGELOG.md) lists the features in each version.

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Report a bug](https://github.com/hxr4/ripple/issues/new/choose)

## License

Ripple is available under the [MIT License](LICENSE).
