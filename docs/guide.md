# Ripple 3.4.1

For the public 3.4.0 build 11, see the [previous guide](https://github.com/hxr4/ripple/blob/8fb66c8fb093de7eea934d038811a2eb5f0325e6/docs/guide.md).

Choose **Check for Updates** in the Ripple menu to open [GitHub releases](https://github.com/hxr4/ripple/releases). Downloads and installation are manual.

Open Ripple in Applications. Its overlapping squares appear in the menu bar. Copy text normally, then press ⌥V to find it. Type to search saved clips by content and source app. Search terms can appear in any order. The Code filter recognizes common snippets and shell commands. Screenshots shows up to 24 recent images from your Mac’s screenshot folder.

| Shortcut | Action |
|---|---|
| ⌃1 through ⌃9 | Paste a permanent slot with Touch ID |
| ⌘R | Rename a saved clip or pin. Return saves, Escape cancels, blank resets. |
| ⌥V | Open or close Ripple |
| ⌘S inside Ripple | Save current plain text or a clipboard image |
| ⇧⌘S inside Ripple | Also keep supported formatting from a trusted source |
| ⌘V | Ordinary paste in your app |
| ↑ or ↓ | Select an item, including while previewing |
| Tab or Shift Tab | Switch History, Code, Images, Screenshots and Pinned |
| Return or click | Paste into the previous app when allowed, otherwise copy ordinary clips |
| Shift Return | Paste or copy without rich formatting |
| ⌘1 through ⌘9 | Choose by position |
| ⌘C | Copy the selection and close |
| ⇧⌘C | Copy recognized text from an image or plain text from a formatted clip |
| ⌘Y | Preview a clip or return to the list |
| ⌘P | Temporarily pin an item or unpin it |
| ⌘Delete | Remove an ordinary or temporary clip |
| Escape | Leave preview or close the panel |

### Choose a pin

For a confidential value, choose **New Secure Pin…** in the menu bar. Type directly in the masked field and use a generic optional name. Keep a separate recovery copy. Ripple skips byte-identical copies of an indexed pin after restart, including when Privacy Mode is off. A different encoding or an excerpt is a new item.

Hover over a clip in ⌥V and right-click it. Choose **Temporary Pin** to keep it through sleep until Ripple exits, or **Permanent Pin** to keep it after restart. Either option works on screenshots and saves a snapshot of the image. A permanent pin moves out of ordinary history into a locked slot. Confirm the recovery warning to save. Right-click and confirm to delete it. Permanent pins have no preview, unpin, copy-only or downgrade operation. Use non-sensitive names since names remain visible. The original system clipboard and screenshot files stay untouched.

**Upgrade** from 3.4.0 or earlier to 3.4.1 using **Upgrade Permanent Pins** in the menu. Verify you have originals elsewhere first. History collection waits for setup. Touch ID authorizes a one-way file replacement after verification. If you see Retry Keychain, allow access to the Ripple key and retry. Normal ⌘V remains available. Adding or removing a fingerprint, losing Keychain access or moving to another Mac can prevent future access. The old version cannot read the upgraded file.

**Paste** from Pinned with Return, or use ⌃1–9. Slots stay numbered when other pins are deleted. New pins fill the lowest free number. If macOS Spaces or another app takes the shortcut, use Pinned instead. Authentication is required for each paste by default. Verify the app in the prompt. Ripple cannot verify the website. Text is inserted as plain text via Accessibility and some fields reject this operation. Image transfers are off by default. Choose **Allow Protected Image Transfers** only when you accept brief exposure on the local clipboard. Approval resets on lock, sleep, shielding, pause or quit. A changed destination, cancellation or failed authentication stops delivery.

### Choose when to authenticate

Use **Require Touch ID** in the menu bar. Choose **Every paste** (default), 5, 15, 30 or 60 minutes, or **Until lock or quit**. Approve the warning before enabling session access. The first successful protected text paste starts a fixed interval for all permanent text pins. Repeated pastes do not extend the deadline. Anyone at the unlocked Mac can paste them during this time. Protected images and migrations always prompt separately.

Choose **Lock Pins Now** in the menu bar or **Lock pins now** in the picker footer to end access immediately. Sleep, screen lock, user switching, pause, Screen Shield and quitting also end the session. macOS may request authentication sooner. Changing the setting ends an active session. The setting persists across restart, but access does not.

### Search, transform and present

Fuzzy search accepts ordered letters in the first 512 characters, while literal matching covers the whole clip. Separate terms with spaces. For ordinary text, **Developer Tools** copies the transformed result without modifying the saved source. JSON conversion reserializes arrays and objects and can change key order, duplicate keys or number formatting. Base64 decoding expects UTF-8. No tool runs shell commands.

**Screen Shield** in the menu closes Ripple’s picker and blocks shortcuts until disabled. Use it before presenting. It cannot suppress screenshots of a destination or reliably detect every capture. It pauses collection and skips the last copy on return.

### App exclusions

Choose **Exclude Apps from History** and check a running app to exclude. Uncheck its entry to allow it again. Existing clips remain. Source identification is best effort. Pause Ripple when switching rapidly between sensitive apps.

### Privacy Mode

The shield in the search bar and Privacy Mode in the menu bar control the same setting. On filters likely secrets. Off allows sensitive text. Right-click the shield or use **Restore Privacy Mode** to select 5, 15 (default), 30 or 60 minutes. Changing the duration while off restarts the timer. An old unlimited interval becomes 15 minutes on upgrade. Lock, sleep, switching users, Screen Shield or quitting restore protection earlier. Switching protection on does not erase previously captured data. Use ⌘Delete to remove a sensitive entry.

### Permissions

Ripple checks two operations independently. **Field Access Active** means macOS reports Accessibility trust for the running app. Protected text goes directly to a supported field. **Automatic Paste Active** refers to sending a paste keystroke for ordinary clips and protected images. If a protected text paste fails, check the field access message. A website or terminal can reject insertion even when macOS allows Accessibility.

If the footer says Copy instead of Paste, use the Ripple menu bar icon and choose Set Up Automatic Paste. In System Settings → Privacy & Security → Accessibility, approve the copy in Applications. If an old Ripple entry is already on but the new build lacks access, remove only the old Ripple entry and add the installed app again. Quit and reopen if necessary. Ripple rechecks event-posting access each time the picker opens. Ordinary entries remain available for manual copy.

Allow clipboard access when prompted. For background collection, select Always Allow for Ripple in Paste from Other Apps if available. Allow access to the screenshot directory when prompted. Launch at Login is optional in the menu.

### Privacy and limits

Filtered automatic text capture is the default. Ripple checks for new copies about every 450 milliseconds. A rejected item is still available through regular ⌘V. Copies made in quick succession may be missed. Uncheck **Automatically Save Text** to switch to manual saving. Both this preference and pause persist after sleep and relaunch. Use Launch at Login if you want Ripple to start after signing in. Turning it off does not delete existing clips. Use Clear History for that.

Ripple skips multiple items, Finder file references, known password-manager sources and explicitly concealed copies. Privacy Mode also skips likely secrets. Manual and automatic text inputs have a 64 KiB limit. If text or a requested formatted representation exceeds 65,536 bytes, Ripple shows **Too large to save (64 KB limit)** and skips the item. The system clipboard is unchanged. Explicitly saved UTF-8 RTF or HTML has a separate 64 KiB limit. The preview displays up to 64,000 characters. PNG and TIFF clipboard images require manual saving and have a 20 MiB input limit. Images and encoded formats can hide secrets. OCR can misread characters. Review text before using it in a terminal.

The history holds up to 80 clips or 40 MiB of payload, including up to 20 MiB pinned. Use **Keep Unpinned History** for 15 minutes, 1 hour (default), 6 hours, 24 hours or until sleep or quit. Entries expire at the selected age or earlier on lock, system or display sleep, user switching or quit. Clear History removes all clips and pins, including the permanent file. The full [privacy policy](../PRIVACY.md) is also available from the menu bar.
