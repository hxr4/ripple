<div align="center">

# Ripple

**Copy as usual. Find earlier text with ⌥V.**

Native clipboard history for Apple silicon Macs · macOS 14+ · Swift

[Download](https://github.com/hxr4/ripple/releases/latest) · [About](docs/about.md) · [Keyboard shortcuts](docs/guide.md) · [Build from source](#build-from-source) · [Privacy policy](PRIVACY.md) · [Security review](docs/privacy-review.md)

<img src="docs/assets/picker.png" width="636" alt="Ripple showing six sample clipboard items, with a Git command selected and filters for code, images, screenshots and pinned items">

<sub>Illustrative 3.0 layout with sample history. Version 3.1 adds a capture mode indicator. On macOS 26 and later, Ripple uses Liquid Glass.</sub>

</div>

## Why use Ripple?

Copy a terminal command with **⌘C**. Keep working. When you need the command again, press **⌥V**, type `git`, and hit **Return**. With Accessibility enabled, Ripple pastes it into the app you were using. **⌘V still works as usual.**

**New in 3.2** — Filtered automatic text history is on by default. If Ripple skips a likely secret, your current copy stays on the system clipboard and **⌘V** still pastes it. No extra save step is needed for ordinary text.

To work without background collection, uncheck **Automatically Save Filtered Text** in the menu bar. Your capture setting and pause choice survive sleep and restart. History and pins do not. Images still require **⌘S** inside the picker.

If you only need the last thing you copied, ordinary paste is already the fastest option. macOS also has [clipboard history in Spotlight](https://support.apple.com/en-euro/guide/mac-help/mchl40d5b86b/27/mac/27). Apple’s documented flow opens Spotlight with ⌘Space, switches to the clipboard with ⌘4, copies the selected result with ⌘C, and uses ⌘V at the destination. Ripple earns its spot in the menu bar when you do this often.

| When you need to… | What Ripple lets you do |
| --- | --- |
| Paste an earlier copy | Open with **⌥V** and hit **Return**, or choose a visible item with **⌘1–9**. Automatic paste requires Accessibility. |
| Reuse a snippet | Filter for **Code**, search by words or source app, and preview indentation in a monospaced font with **⌘Y**. |
| Quote a web page without its styling | Use **⇧Return** for plain text. Save trusted formatting with **⇧⌘S** first. Regular Return preserves it. |
| Send a screenshot you saved but never copied | Tab to **Screenshots** and choose a recent capture directly from your screenshot folder. |
| Get an error message out of an image | Select the image and press **⇧⌘C**. Apple Vision copies recognized text locally. Check the result before running a command. |
| Keep a few items handy during a task | Pin them with **⌘P**. Pins expire like other clips after one hour or earlier on sleep, session deactivation or quit. |

## Install

1. Download the **[latest release](https://github.com/hxr4/ripple/releases/latest)** for Apple silicon. Choose the installer package or unzip the archive and drag Ripple to Applications. Quit an older copy before updating.
2. Open Ripple from Applications. Look for two overlapping squares in the menu bar. Allow clipboard access when prompted and folder access if you want screenshot browsing.
3. Choose **Set Up Automatic Paste** in the menu and grant Accessibility to Ripple if you want Return to paste. Without it, Return copies the item and you can paste with ⌘V.
4. Copy an ordinary note and press **⌥V**. Type to search. Use **↑ ↓** to navigate, **Tab** to change filters, and **Esc** to dismiss.

**Signing status.** The app is ad hoc signed. The installer is unsigned and neither download is notarized. Gatekeeper may block downloaded builds. You can inspect and build the source below. An update may require granting Accessibility again. See the [setup and troubleshooting guide](docs/guide.md).

## What stays on your Mac

| Control | What it does |
| --- | --- |
| **Encrypted history** | Apple CryptoKit seals clip content with AES-256-GCM using an in-memory session key. Closing the picker releases the decrypted list. |
| **Automatic text history** | Screens new plain-text copies locally. No automatic images or rich formatting. Enabling or resuming skips the preceding copy. |
| **Credential filtering** | Rejects recognized password-manager markers, common API key patterns, private keys, likely passwords, PINs and authorization headers. The entire matching clip is skipped. |
| **Short retention** | History stays in memory. Items and pins expire after an hour, with periodic cleanup. Sleep, session deactivation and quit clear clips and discard the keys. |
| **Your controls** | **⌘Delete** removes one item. **Clear History** removes all clips and pins. **Pause Clipboard** stops new captures. |

Ripple uses no account, ad tracking, clipboard database or upload service. It holds up to 80 clips in a 40 MiB payload budget. On-demand OCR and screenshot copies do not automatically enter history.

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
