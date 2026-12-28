# Ripple 3

Open Ripple in Applications. Its overlapping squares appear in the menu bar. Press ⌥V to search recent copies by content and source app. Search terms can appear in any order. The Code filter recognizes common snippets and shell commands. Screenshots shows up to 24 recent images from your Mac’s screenshot folder.

| Shortcut | Action |
|---|---|
| ⌥V | Open or close Ripple |
| ⌘V | Ordinary paste in your app |
| ↑ or ↓ | Select an item, including while previewing |
| Tab or Shift Tab | Switch History, Code, Images, Screenshots and Pinned |
| Return or click | Paste into the previous app when allowed, otherwise copy |
| Shift Return | Paste or copy without rich formatting |
| ⌘1 through ⌘9 | Choose by position |
| ⌘C | Copy the selection and close |
| ⇧⌘C | Copy recognized text from an image or plain text from a formatted clip |
| ⌘Y | Preview a clip or return to the list |
| ⌘P | Pin or unpin a history item |
| ⌘Delete | Remove a clip from Ripple |
| Escape | Leave preview or close the panel |

### Permissions

If the footer says Copy instead of Paste, use the Ripple menu bar icon and choose Set Up Automatic Paste. In System Settings → Privacy & Security → Accessibility, approve the copy in Applications. If an old Ripple entry is already on but the new build lacks access, remove only the old Ripple entry and add the installed app again. Quit and reopen if necessary. Ripple rechecks event-posting access each time the picker opens. You can always copy and use ordinary ⌘V.

Allow clipboard access when prompted. For background collection, select Always Allow for Ripple in Paste from Other Apps if available. Allow access to the screenshot directory when prompted. Launch at Login is optional in the menu.

### Privacy and limits

History and pins live in memory until you quit or clear them. Clearing history leaves the macOS clipboard and screenshot files intact. Ripple uses no network service or history database. Explicitly concealed and transient items are skipped. Some apps copy secrets without marking them. Pause Clipboard from the menu before copying sensitive content.

Ripple checks the clipboard change counter roughly every 450 milliseconds. Rapid successive copies can be missed. The history holds up to 80 entries within a 40 MiB payload budget, including up to 20 MiB pinned. Text is limited to 1 MiB with optional RTF or HTML under 2 MiB. Previews show up to 64,000 characters. PNG and TIFF clips have a 20 MiB input limit. Finder file references are skipped. Screenshot images are read on demand. Text recognition runs locally only when requested, uses the fast Vision model and can miss small text or misread code. Check results before using them. The source app is inferred from the foreground app.
