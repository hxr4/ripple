import AppKit
import ApplicationServices
import Carbon.HIToolbox
import LocalAuthentication

extension Controller {
  func registerSlots() {
    for key in slotKeys.values { UnregisterEventHotKey(key) }
    slotKeys.removeAll()
    h.shortcuts = []
    guard !h.shielded, !h.paused, !h.suspended, !shield else { return }
    let codes = [
      kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7,
      kVK_ANSI_8, kVK_ANSI_9,
    ]
    for slot in h.slots where slot.number <= codes.count {
      var ref: EventHotKeyRef?
      let id = EventHotKeyID(signature: 0x5250_504C, id: UInt32(10 + slot.number))
      if RegisterEventHotKey(
        UInt32(codes[slot.number - 1]), UInt32(controlKey), id, GetApplicationEventTarget(), 0, &ref
      ) == noErr {
        slotKeys[slot.number] = ref
      }
    }
    h.shortcuts = Set(slotKeys.keys)
  }

  var sharing: Bool {
    shield || panel.hasActiveWindowSharingSession
      || NSScreen.screens.contains {
        guard
          let number = $0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        else { return false }
        return CGDisplayIsInMirrorSet(number.uint32Value) != 0
      }
  }
  @objc func displayChanged() {
    let hidden = sharing
    guard hidden != h.shielded else { return }
    hide()
    cancelSecure()
    h.setShield(hidden)
    register()
    startPolling()
  }
  @objc func toggleShield() {
    shield.toggle()
    UserDefaults.standard.set(shield, forKey: "screenShield")
    displayChanged()
  }
  @objc func changePrivacyTimer(_ item: NSMenuItem) { h.setPrivacyMinutes(item.tag) }
  @objc func changePinTimer(_ item: NSMenuItem) {
    if item.tag == h.pinMinutes { return }
    if item.tag >= 0 && (h.pinMinutes < 0 || item.tag == 0) {
      let a = NSAlert()
      a.messageText = "Reuse Touch ID for text pins?"
      a.informativeText =
        "After the first successful paste, anyone using this unlocked Mac can paste your permanent text pins without another prompt. The session ends on lock, sleep, pause, Screen Shield or quit. Use Lock Pins Now to end it earlier."
      a.addButton(withTitle: "Cancel")
      a.addButton(withTitle: "Enable")
      guard a.runModal() == .alertSecondButtonReturn else { return }
    }
    lockNow()
    h.setPinMinutes(item.tag)
  }
  @objc func lockNow() {
    auth?.invalidate()
    auth = nil
    h.lockPins()
  }
  @objc func retryPins() {
    h.restorePins()
    h.count = NSPasteboard.general.changeCount
    startPolling()
  }
  @objc func toggleExcluded(_ sender: NSMenuItem) {
    if let id = sender.representedObject as? String { h.toggleExcluded(id) }
  }
  @objc func imagePermission() {
    if allowImageTransfer {
      allowImageTransfer = false
      clearImage()
      return
    }
    let alert = NSAlert()
    alert.messageText = "Allow image transfers until lock or quit?"
    alert.informativeText =
      "After Touch ID, a protected image replaces the local clipboard. Other apps may read it before Ripple clears it after 1.5 seconds. A crash can prevent cleanup. Protected text never uses this transfer."
    alert.addButton(withTitle: "Cancel")
    alert.addButton(withTitle: "Allow")
    if alert.runModal() == .alertSecondButtonReturn && !sharing && !h.suspended {
      allowImageTransfer = true
    }
  }
  @objc func createSecurePin() {
    guard !sharing, !h.suspended, auth == nil, secureDialog == nil, h.canCollect else { return }
    hide()
    let a = NSAlert()
    a.messageText = "New secure pin"
    a.informativeText =
      "Type the value directly. Only the name appears in Ripple. Changing fingerprints or Macs can make the value unrecoverable. Keep a backup elsewhere."
    let name = NSTextField(frame: NSRect(x: 0, y: 38, width: 320, height: 26))
    name.placeholderString = "Visible name (optional)"
    let field = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 26))
    field.placeholderString = "Private value"
    let view = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 65))
    view.addSubview(name)
    view.addSubview(field)
    a.accessoryView = view
    a.addButton(withTitle: "Save Pin")
    a.addButton(withTitle: "Cancel")
    a.window.initialFirstResponder = field
    a.window.sharingType = .none
    secureDialog = a
    defer {
      field.stringValue = ""
      name.stringValue = ""
      secureDialog = nil
    }
    guard a.runModal() == .alertFirstButtonReturn, !sharing, !h.suspended else { return }
    do { try h.createSecret(field.stringValue, name: name.stringValue) } catch {
      field.stringValue = ""
      notice("Pin not saved. Check the name, size, duplicate pins, Touch ID and Keychain.")
    }
  }
  @objc func retentionChanged(_ sender: NSMenuItem) { h.retention = sender.tag }
  func cancelSecure() {
    if let dialog = secureDialog, NSApp.modalWindow === dialog.window { NSApp.abortModal() }
    allowImageTransfer = false
    h.lockPins()
    auth?.invalidate()
    auth = nil
    clearImage()
  }
  private func clearImage() {
    if let change = imageChange, NSPasteboard.general.changeCount == change {
      NSPasteboard.general.clearContents()
    }
    imageChange = nil
  }
  func notice(_ text: String) {
    let alert = NSAlert()
    alert.messageText = "Ripple"
    alert.informativeText = text
    alert.runModal()
  }
  func authenticate(
    _ reason: String, focus: ((Duration) -> DeliveryFocus)? = nil,
    _ completion: @escaping (LAContext) throws -> Void
  ) {
    guard auth == nil, !sharing, !h.suspended, !h.paused else {
      NSSound.beep()
      return
    }
    let context = LAContext()
    context.localizedFallbackTitle = ""
    context.touchIDAuthenticationAllowableReuseDuration = 0
    guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else {
      notice("Touch ID unavailable. Check enrollment and unlock your Mac first.")
      return
    }
    auth = context
    let epoch = h.sessionEpoch
    context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) {
      success, error in
      let start = ContinuousClock.now
      DispatchQueue.main.async {
        func finish() {
          if self.h.authorization() !== context { context.invalidate() }
          if self.auth === context { self.auth = nil }
        }
        func deliver() {
          guard self.auth === context, !self.sharing, !self.h.suspended, !self.h.paused,
            self.h.sessionEpoch == epoch, !self.panel.isVisible
          else {
            finish()
            return
          }
          guard success else {
            finish()
            if let code = (error as? LAError)?.code,
              code != .userCancel && code != .appCancel && code != .systemCancel
            {
              self.notice("Touch ID did not authorize the operation (\(code.rawValue)).")
            }
            return
          }
          switch focus?(start.duration(to: .now)) ?? .ready {
          case .wait:
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) { deliver() }
          case .cancel:
            finish()
            self.notice(
              "Paste canceled. The original app and field did not regain focus. Click in the destination and try again."
            )
          case .ready:
            defer { finish() }
            do { try completion(context) } catch {
              let failure = error as NSError
              self.notice(
                "Could not decrypt this pin (\(failure.domain) \(failure.code)). Check Touch ID enrollment and Keychain access."
              )
            }
          }
        }
        deliver()
      }
    }
  }
  @objc func migratePins() {
    if h.paused {
      notice("Resume Ripple in the menu before upgrading pins.")
      return
    }
    hide()
    let a = NSAlert()
    a.messageText = "Protect existing pins with Touch ID?"
    a.informativeText =
      "This one-way upgrade replaces the old file. Older builds cannot open the new file. Pins become unreadable if fingerprints change or you move to another Mac. Keep originals in a password manager."
    a.addButton(withTitle: "Upgrade")
    a.addButton(withTitle: "Cancel")
    if a.runModal() == .alertFirstButtonReturn {
      authenticate("verify and upgrade permanent pins on this Mac") { context in
        try self.h.upgrade(
          using: context, allowed: { self.auth === context && !self.sharing && !self.h.suspended })
        self.startPolling()
      }
    }
  }

  // Ask the actual target. A keyboard-event preflight does not test AX text insertion.
  private func focused(_ pid: pid_t, report: Bool = false) -> AXUIElement? {
    let app = AXUIElementCreateApplication(pid)
    AXUIElementSetMessagingTimeout(app, 0.6)
    var value: CFTypeRef?
    let status = AXUIElementCopyAttributeValue(
      app, kAXFocusedUIElementAttribute as CFString, &value)
    guard status == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
      if report {
        if status == .apiDisabled || !AXIsProcessTrusted() {
          let alert = NSAlert()
          alert.messageText = "macOS denied field access"
          alert.informativeText =
            "The running Ripple build could not read the focused field (AX \(status.rawValue)). If Ripple is already enabled, remove the old entry and add /Applications/Ripple.app. Quit and reopen Ripple after granting access."
          alert.addButton(withTitle: "Open Accessibility")
          alert.addButton(withTitle: "Cancel")
          if alert.runModal() == .alertFirstButtonReturn { requestFieldAccess() }
        } else {
          notice(
            "This app did not provide a focused field (AX \(status.rawValue)). Click inside a text document and try again."
          )
        }
      }
      return nil
    }
    return (value as! AXUIElement)
  }
  @objc func requestFieldAccess() {
    let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
    _ = AXIsProcessTrustedWithOptions(options as CFDictionary)
    NSWorkspace.shared.open(
      URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
  }

  func pasteSlot(_ number: Int) {
    guard secureDialog == nil, auth == nil, !sharing, !h.paused, !h.suspended,
      let slot = h.slots.first(where: { $0.number == number }),
      let destination = panel.isVisible ? target : NSWorkspace.shared.frontmostApplication
    else {
      NSSound.beep()
      return
    }
    hide()
    if slot.image == true && !allowImageTransfer {
      notice(
        "Protected images require temporary clipboard access. Choose Allow Protected Image Transfers in the Ripple menu."
      )
      return
    }
    let pid = destination.processIdentifier
    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else {
      notice("The destination app changed. Focus a field and try again.")
      return
    }
    guard let field = focused(pid, report: true) else { return }
    func check(_ elapsed: Duration) -> DeliveryFocus {
      guard !destination.isTerminated, !self.sharing, !self.h.suspended, !self.h.paused,
        !self.panel.isVisible,
        self.h.slots.contains(where: { $0.id == slot.id })
      else { return .cancel }
      let active = NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
      let same = active ? self.focused(pid).map { CFEqual(field, $0) } : nil
      return DeliveryFocus.decision(originalApp: active, originalField: same, elapsed: elapsed)
    }
    let sessionEligible = slot.image == false && h.pinMinutes >= 0
    func deliver(_ payload: SessionVault.Payload, _ context: LAContext, reused: Bool) {
      guard check(.milliseconds(100)) == .ready,
        reused ? self.h.authorization() === context : self.auth === context
      else {
        self.notice("Paste canceled because access or the destination changed.")
        return
      }
      if let image = payload.data {
        guard self.allowImageTransfer, slot.image == true else { return }
        guard CGPreflightPostEventAccess() else {
          self.notice(
            "Image paste requires keyboard event access. Use Set Up Automatic Paste in the Ripple menu."
          )
          return
        }
        self.sendImage(image, .init(payload.type), to: pid)
      } else {
        // Never put protected text on any pasteboard, even as a compatibility fallback.
        let result = AXUIElementSetAttributeValue(
          field, kAXSelectedTextAttribute as CFString, payload.title as CFString)
        if result != .success {
          self.notice(
            "The field rejected direct text insertion (AX \(result.rawValue)). Ripple kept the pin off the clipboard."
          )
        } else if sessionEligible && !reused && self.auth === context && !self.sharing {
          self.h.rememberAuthorization(context)
        }
      }
    }
    if sessionEligible, let context = h.authorization() {
      guard check(.milliseconds(100)) == .ready else {
        NSSound.beep()
        return
      }
      do {
        let payload = try slot.unlock(using: context)
        deliver(payload, context, reused: true)
        return
      } catch {
        // macOS may revoke an authorization before our deadline. Reauthenticate.
        h.lockPins()
      }
    }
    let action =
      slot.image == true ? "replace the local clipboard briefly and paste image" : "paste pin"
    let suffix =
      sessionEligible
      ? " and unlock text pins "
        + (h.pinMinutes == 0 ? "until lock or quit" : "for " + History.durationLabel(h.pinMinutes))
      : ""
    authenticate(
      "\(action) \(number) into \(destination.localizedName ?? "the current app")\(suffix)",
      focus: check
    ) { context in
      let payload = try slot.unlock(using: context)
      deliver(payload, context, reused: false)
    }
  }
  private func sendImage(_ data: Data, _ type: NSPasteboard.PasteboardType, to pid: pid_t) {
    let board = NSPasteboard.general
    let item = NSPasteboardItem()
    guard item.setData(Data(), forType: .init("org.nspasteboard.ConcealedType")),
      item.setData(Data(), forType: .init("org.nspasteboard.TransientType")),
      item.setData(data, forType: type)
    else { return }
    board.prepareForNewContents(with: .currentHostOnly)
    guard board.writeObjects([item]) else { return }
    let change = board.changeCount
    imageChange = change
    h.count = change
    guard NSWorkspace.shared.frontmostApplication?.processIdentifier == pid else {
      clearImage()
      return
    }
    for down in [true, false] {
      let event = CGEvent(keyboardEventSource: nil, virtualKey: 9, keyDown: down)
      event?.flags = .maskCommand
      event?.postToPid(pid)
    }
    let cleanup = Timer(timeInterval: 1.5, repeats: false) { [weak self] _ in
      if self?.imageChange == change { self?.clearImage() }
    }
    RunLoop.main.add(cleanup, forMode: .common)
  }
}
