import AppKit
import ApplicationServices
import Carbon.HIToolbox
import LocalAuthentication

extension Controller {
  func registerSlots() {
    for key in slotKeys.values { UnregisterEventHotKey(key) }
    slotKeys.removeAll()
    h.shortcuts = []
    guard !h.paused, !h.suspended, !shield else { return }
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
    if sharing {
      hide()
      cancelSecure()
    }
  }
  @objc func toggleShield() {
    shield.toggle()
    UserDefaults.standard.set(shield, forKey: "screenShield")
    hide()
    cancelSecure()
    register()
  }
  @objc func retentionChanged(_ sender: NSMenuItem) { h.retention = sender.tag }
  func cancelSecure() {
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
          context.invalidate()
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
    hide()
    let a = NSAlert()
    a.messageText = "Protect existing pins with Touch ID?"
    a.informativeText =
      "This replaces the old file. Pins become unreadable if fingerprints change or you move to another Mac. Keep originals in a password manager."
    a.addButton(withTitle: "Upgrade")
    a.addButton(withTitle: "Cancel")
    if a.runModal() == .alertFirstButtonReturn {
      authenticate("upgrade permanent pins on this Mac") { _ in try self.h.upgrade() }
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
    guard auth == nil, !sharing, !h.paused, !h.suspended,
      let slot = h.slots.first(where: { $0.number == number }),
      let destination = panel.isVisible ? target : NSWorkspace.shared.frontmostApplication
    else {
      NSSound.beep()
      return
    }
    hide()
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
    authenticate(
      "paste pin \(number) into \(destination.localizedName ?? "the current app")", focus: check
    ) { context in
      let payload = try slot.unlock(using: context)
      guard check(.milliseconds(100)) == .ready else {
        self.notice("Paste canceled because the destination changed during decryption.")
        return
      }
      if let image = payload.data {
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
        }
      }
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
    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
      if self.imageChange == change { self.clearImage() }
    }
  }
}
