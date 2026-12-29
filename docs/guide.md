# Ripple 3.3

Open Ripple in Applications. Its overlapping squares appear in the menu bar. Copy text normally, then press ⌥V to find it. Type to search saved clips by content and source app. Search terms can appear in any order. The Code filter recognizes common snippets and shell commands. Screenshots shows up to 24 recent images from your Mac’s screenshot folder.

| Shortcut | Action |
|---|---|
| ⌥V | Open or close Ripple |
| ⌘S inside Ripple | Save current plain text or a clipboard image |
| ⇧⌘S inside Ripple | Also keep supported formatting from a trusted source |
| ⌘V | Ordinary paste in your app |
| ↑ or ↓ | Select an item, including while previewing |
| Tab or Shift Tab | Switch History, Code, Images, Screenshots and Pinned |
| Return or click | Paste into the previous app when allowed, otherwise copy |
| Shift Return | Paste or copy without rich formatting |
| ⌘1 through ⌘9 | Choose by position |
| ⌘C | Copy the selection and close |
| ⇧⌘C | Copy recognized text from an image or plain text from a formatted clip |
| ⌘Y | Preview a clip or return to the list |
| ⌘P | Temporarily pin an item or unpin it |
| ⌘Delete | Remove a clip from Ripple |
| Escape | Leave preview or close the panel |

### Choose a pin

Hover over a clip in ⌥V and right-click it. Choose **Temporary Pin** to keep it through sleep until Ripple exits, or **Permanent Pin** to keep it after restart. Either option works on screenshots and saves a snapshot of the image. Open Pinned to change the type, unpin or remove a clip. Converting a permanent pin to temporary deletes the stored copy.

### Privacy Mode

The shield in the search bar and Privacy Mode in the menu bar control the same setting. On filters likely secrets. Off allows sensitive text for up to 15 minutes. Sleep, session deactivation and restarting restore protection sooner. Switching protection on does not erase previously captured data. Use ⌘Delete to remove a sensitive entry.

### Permissions

If the footer says Copy instead of Paste, use the Ripple menu bar icon and choose Set Up Automatic Paste. In System Settings → Privacy & Security → Accessibility, approve the copy in Applications. If an old Ripple entry is already on but the new build lacks access, remove only the old Ripple entry and add the installed app again. Quit and reopen if necessary. Ripple rechecks event-posting access each time the picker opens. You can always copy and use ordinary ⌘V.

Allow clipboard access when prompted. For background collection, select Always Allow for Ripple in Paste from Other Apps if available. Allow access to the screenshot directory when prompted. Launch at Login is optional in the menu.

### Privacy and limits

Filtered automatic text capture is the default. Ripple checks for new copies about every 450 milliseconds. A rejected item is still available through regular ⌘V. Copies made in quick succession may be missed. Uncheck **Automatically Save Text** to switch to manual saving. Both this preference and pause persist after sleep and relaunch. Use Launch at Login if you want Ripple to start after signing in. Turning it off does not delete existing clips. Use Clear History for that.

Ripple skips multiple items, Finder file references, known password-manager sources and explicitly concealed copies. Privacy Mode also skips likely secrets. Manual and automatic text inputs have a 64 KiB limit. Explicitly saved UTF-8 RTF or HTML has a separate 64 KiB limit. The preview displays up to 64,000 characters. PNG and TIFF clipboard images require manual saving and have a 20 MiB input limit. Images and encoded formats can hide secrets. OCR can misread characters. Review text before using it in a terminal.

The history holds up to 80 clips or 40 MiB of payload, including up to 20 MiB pinned. Unpinned entries expire one hour after capture or earlier on sleep, session deactivation or quit. Clear History removes all clips and pins, including the permanent file. The full [privacy policy](../PRIVACY.md) is also available from the menu bar.
