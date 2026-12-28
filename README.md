<div align="center">

# Ripple

**Find an earlier copy and paste it without leaving the app you’re in.**

Native clipboard history for Apple silicon Macs · macOS 14+ · Swift

[Download](https://github.com/hxr4/ripple/releases/latest) · [About](docs/about.md) · [Keyboard shortcuts](docs/guide.md) · [Build from source](#build-from-source) · [Privacy](#what-stays-on-your-mac)

<img src="docs/assets/picker.png" width="636" alt="Ripple showing six sample clipboard items, with a Git command selected and filters for code, images, screenshots and pinned items">

<sub>Sample history with a solid background for the preview. On macOS 26 and later, Ripple uses Liquid Glass.</sub>

</div>

## Why use Ripple?

You copied a terminal command, then a link, then a line from a bug report. Now you need the command again. Press **⌥V**, type `git`, and press **Return**. Ripple pastes the matching command into the app you were using. **⌘V still works as usual.**

If you only need the last thing you copied, ordinary paste is already the fastest option. macOS also has [clipboard history in Spotlight](https://support.apple.com/en-euro/guide/mac-help/mchl40d5b86b/27/mac/27). Apple’s documented flow opens Spotlight with ⌘Space, switches to the clipboard with ⌘4, copies the selected result with ⌘C, and uses ⌘V at the destination. Ripple earns its spot in the menu bar when you do this often.

| When you need to… | What Ripple lets you do |
| --- | --- |
| Paste an earlier copy | Open with **⌥V** and hit **Return**, or choose a visible item with **⌘1–9**. Automatic paste requires Accessibility. |
| Reuse a snippet | Filter for **Code**, search by words or source app, and preview indentation in a monospaced font with **⌘Y**. |
| Quote a web page without its styling | Use **⇧Return** for plain text. Regular Return preserves supported RTF or HTML formatting. |
| Send a screenshot you saved but never copied | Tab to **Screenshots** and choose a recent capture directly from your screenshot folder. |
| Get an error message out of an image | Select the image and press **⇧⌘C**. Apple Vision copies recognized text locally. Check the result before running a command. |
| Keep a few items handy during a task | Pin them with **⌘P**. Pins and history disappear when Ripple quits. |

## Install

1. Download the **[latest release](https://github.com/hxr4/ripple/releases/latest)** for Apple silicon. Choose the installer package or unzip the archive and drag Ripple to Applications. Quit an older copy before updating.
2. Open Ripple from Applications. Look for two overlapping squares in the menu bar. Allow clipboard access when prompted and folder access if you want screenshot browsing.
3. Choose **Set Up Automatic Paste** in the menu and grant Accessibility to Ripple if you want Return to paste. Without it, Return copies the item and you can paste with ⌘V.
4. Copy a few items, press **⌥V**, and start typing. Use **↑ ↓** to navigate, **Tab** to change filters, and **Esc** to dismiss.

**Signing status.** The app is ad hoc signed. The installer is unsigned and neither download is notarized. Gatekeeper may block downloaded builds. You can inspect and build the source below. An update may require granting Accessibility again. See the [setup and troubleshooting guide](docs/guide.md).

## What stays on your Mac

Ripple keeps up to **80 clips** within a **40 MiB payload budget** in memory. It has no account, analytics, cloud service, or clipboard database. Screenshot previews load when you open that filter. OCR only runs on request.

Ripple skips recognized concealed and transient items. Some apps copy passwords or tokens without marking them. **Pause Clipboard** before copying sensitive material. **Clear History** removes Ripple’s clips and pins. It leaves the system clipboard, Spotlight history, and original screenshot files alone.

The trade-offs are deliberate. History ends with the session. Finder file references are skipped, and very rapid copies can fall between checks. See [limits and permissions](docs/guide.md#privacy-and-limits) for details.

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
