# Contributing

Open an issue to discuss a behavior change. Include the macOS version, expected behavior and a small example using invented clipboard contents. Never post real clipboard history, secrets or private screenshots.

Run `./scripts/test.sh` and `./build.sh` before submitting changes. Format Swift sources with `swift format format --in-place Sources/Ripple/*.swift Tests/main.swift`. Include a regression test for clipboard changes.

- `Sources/Ripple/main.swift` manages the menu bar, global shortcut, permissions and paste destination.
- `Sources/Ripple/History.swift` handles capture, filters, retention, screenshots and text recognition.
- `Sources/Ripple/Picker.swift` contains the SwiftUI picker and preview.
- `Tests/main.swift` uses a private pasteboard and synthetic images.

For UI changes, test keyboard-only operation, Reduce Motion, a single result, an empty list, and copy-only mode. Keep ordinary ⌘V available to the active application.
