import AppKit
import ApplicationServices
import Carbon.HIToolbox
import LocalAuthentication
import ServiceManagement
import SwiftUI

final class Panel: NSPanel {
  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }
}
let app = NSApplication.shared
let controller = Controller()
func shortcut(_ next: EventHandlerCallRef?, _ event: EventRef?, _ ref: UnsafeMutableRawPointer?)
  -> OSStatus
{
  var identifier = EventHotKeyID()
  guard
    GetEventParameter(
      event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
      MemoryLayout<EventHotKeyID>.size, nil, &identifier) == noErr,
    identifier.signature == 0x5250_504C
  else { return OSStatus(eventNotHandledErr) }
  DispatchQueue.main.async {
    if identifier.id > 10 {
      controller.pasteSlot(Int(identifier.id) - 10)
      return
    }
    if controller.panel.isVisible { controller.dismiss() } else { controller.show() }
  }
  return noErr
}

final class Controller: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuDelegate {
  let h = History()
  var allowImageTransfer = false
  var secureDialog: NSAlert?
  var shield = UserDefaults.standard.bool(forKey: "screenShield")
  var slotKeys = [Int: EventHotKeyRef]()
  var auth: LAContext?
  var imageChange: Int?
  func applicationWillTerminate(_ notification: Notification) { cancelSecure() }
  var status: NSStatusItem!
  var panel: Panel!
  var hotKey: EventHotKeyRef?
  var shareWatch: Timer?
  var polling: Timer?
  var permissions: Timer?
  var monitor: Any?
  var target: NSRunningApplication?
  var opening = false
  var expiry: Timer?
  var top: CGFloat = 0
  func applicationDidFinishLaunching(_ notification: Notification) {
    if NSRunningApplication.runningApplications(
      withBundleIdentifier: Bundle.main.bundleIdentifier ?? ""
    ).count > 1 {
      NSApp.terminate(nil)
      return
    }
    panel = Panel(
      contentRect: NSRect(x: 0, y: 0, width: 660, height: 460),
      styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView], backing: .buffered,
      defer: false)
    panel.sharingType = .none
    NotificationCenter.default.addObserver(
      self, selector: #selector(displayChanged),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    panel.isFloatingPanel = true
    panel.level = .popUpMenu
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.hidesOnDeactivate = false
    panel.delegate = self
    panel.isReleasedWhenClosed = false
    panel.animationBehavior = .none
    panel.appearance = NSAppearance(named: .darkAqua)
    status = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    status.button?.image = NSImage(
      systemSymbolName: "square.on.square", accessibilityDescription: "Ripple")
    status.button?.toolTip = "Ripple • Clipboard"
    let menu = NSMenu()
    menu.delegate = self
    status.menu = menu
    monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
      guard let self, self.panel.isKeyWindow else { return event }
      return self.handle(event) ? nil : event
    }
    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(GetApplicationEventTarget(), shortcut, 1, &spec, nil, nil)
    h.pinsChanged = { [weak self] in
      self?.registerSlots()
      self?.startPolling()
    }
    h.setShield(sharing)
    h.restorePins()
    for name in ["com.apple.screenIsLocked", "com.apple.screenIsUnlocked"] {
      DistributedNotificationCenter.default().addObserver(
        self, selector: #selector(lockChanged(_:)), name: Notification.Name(name), object: nil)
    }
    register()
    h.ready = CGPreflightPostEventAccess()
    let center = NSWorkspace.shared.notificationCenter
    for event in [
      NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
      NSWorkspace.sessionDidResignActiveNotification, NSWorkspace.didWakeNotification,
      NSWorkspace.screensDidWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification,
    ] {
      center.addObserver(self, selector: #selector(sessionChanged(_:)), name: event, object: nil)
    }
    status.button?.appearsDisabled = h.paused
    expiry = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
      self?.h.expire()
    }
    expiry?.tolerance = 2
    startPolling()
    if hotKey == nil { status.button?.toolTip = "Ripple • ⌥V unavailable" }
  }
  func register() {
    registerSlots()
    if let key = hotKey {
      UnregisterEventHotKey(key)
      hotKey = nil
    }
    guard !h.shielded, !shield, !h.paused, !h.suspended else { return }
    let identifier = EventHotKeyID(signature: 0x5250_504C, id: 1)
    RegisterEventHotKey(
      UInt32(kVK_ANSI_V), UInt32(optionKey), identifier, GetApplicationEventTarget(), 0, &hotKey)
  }
  func watchPermission() {
    permissions?.invalidate()
    permissions = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { timer in
      self.h.ready = CGPreflightPostEventAccess()
      if self.h.ready { timer.invalidate() }
    }
    permissions?.tolerance = 0.6
  }
  @objc func enable() {
    hide()
    _ = CGRequestPostEventAccess()
    NSWorkspace.shared.open(
      URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    watchPermission()
  }
  func startPolling() {
    polling?.invalidate()
    guard !h.shielded, h.canCollect, !h.paused, !h.suspended, h.automatic else { return }
    polling = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { _ in self.h.capture() }
    polling?.tolerance = 0.09
  }
  func menuNeedsUpdate(_ menu: NSMenu) {
    if sharing != h.shielded { displayChanged() }
    h.ready = CGPreflightPostEventAccess()
    menu.removeAllItems()
    func add(_ title: String, _ action: Selector) -> NSMenuItem {
      let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
      item.target = self
      menu.addItem(item)
      return item
    }
    if !h.shielded { _ = add("Open Ripple    ⌥V", #selector(openMenu)) }
    if !h.ready {
      _ = add("Set Up Automatic Paste…", #selector(enable))
    } else {
      let item = NSMenuItem(title: "Automatic Paste Active", action: nil, keyEquivalent: "")
      menu.addItem(item)
    }
    if AXIsProcessTrusted() {
      menu.addItem(NSMenuItem(title: "Field Access Active", action: nil, keyEquivalent: ""))
    } else {
      _ = add("Set Up Field Access…", #selector(requestFieldAccess))
    }
    h.checkPrivacy()
    add("Privacy Mode", #selector(togglePrivacy)).state = h.privacyOn ? .on : .off
    func choices(
      _ title: String, _ options: [Int], _ selected: Int, _ action: Selector,
      _ label: (Int) -> String
    ) {
      let parent = NSMenuItem(title: title, action: nil, keyEquivalent: "")
      let list = NSMenu()
      for option in options {
        let item = NSMenuItem(title: label(option), action: action, keyEquivalent: "")
        item.target = self
        item.tag = option
        item.state = selected == option ? .on : .off
        list.addItem(item)
      }
      parent.submenu = list
      menu.addItem(parent)
    }
    choices(
      "Restore Privacy Mode", History.durations, h.privacyMinutes,
      #selector(changePrivacyTimer(_:)), History.durationLabel)
    choices(
      "Require Touch ID", History.pinDurations, h.pinMinutes, #selector(changePinTimer(_:)),
      History.pinDurationLabel)
    if h.authorization() != nil { _ = add("Lock Pins Now", #selector(lockNow)) }
    add("Automatically Save Text", #selector(toggleAutomatic)).state =
      h.automatic ? .on : .off
    add("Screen Shield", #selector(toggleShield)).state = shield ? .on : .off
    if h.legacy {
      _ = add("History Paused • Upgrade Permanent Pins…", #selector(migratePins))
    } else if h.unavailable {
      _ = add("History Paused • Retry Keychain", #selector(retryPins))
    } else if !h.shielded {
      _ = add("New Secure Pin…", #selector(createSecurePin))
      add("Allow Protected Image Transfers", #selector(imagePermission)).state =
        allowImageTransfer ? .on : .off
    }
    let excluded = NSMenu()
    let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
    var apps = [String: String]()
    for app in running {
      guard let id = app.bundleIdentifier?.lowercased(), !Privacy.blockedSource(id) else {
        continue
      }
      apps[id] = app.localizedName ?? id
    }
    for id in h.excludedApps where apps[id] == nil { apps[id] = id }
    for (id, title) in apps.sorted(by: {
      $0.value.localizedStandardCompare($1.value) == .orderedAscending
    }) {
      let item = NSMenuItem(title: title, action: #selector(toggleExcluded(_:)), keyEquivalent: "")
      item.target = self
      item.representedObject = id
      item.state = h.excludedApps.contains(id) ? .on : .off
      excluded.addItem(item)
    }
    let block = NSMenuItem(title: "Exclude Apps from History", action: nil, keyEquivalent: "")
    block.submenu = excluded
    menu.addItem(block)
    let options = NSMenu()
    for (n, title) in zip(
      History.intervals, ["15 minutes", "1 hour", "6 hours", "24 hours", "Until sleep or quit"])
    {
      let choice = NSMenuItem(
        title: title, action: #selector(retentionChanged(_:)), keyEquivalent: "")
      choice.target = self
      choice.tag = n
      choice.state = h.retention == n ? .on : .off
      options.addItem(choice)
    }
    options.addItem(.separator())
    for text in ["Unpinned history always clears on lock,", "system or display sleep, user switching or quit."] {
      options.addItem(NSMenuItem(title: text, action: nil, keyEquivalent: ""))
    }
    let retention = NSMenuItem(title: "Keep Unpinned History", action: nil, keyEquivalent: "")
    retention.submenu = options
    menu.addItem(retention)
    _ = add("Privacy Policy", #selector(showPrivacyPolicy))
    _ = add(h.paused ? "Resume Clipboard" : "Pause Clipboard", #selector(pause))
    _ = add("Clear History…", #selector(clearHistory))
    menu.addItem(.separator())
    _ = add("Clipboard Permissions…", #selector(privacy))
    add("Launch at Login", #selector(login)).state =
      SMAppService.mainApp.status == .enabled ? .on : .off
    menu.addItem(.separator())
    _ = add("Check for Updates", #selector(checkForUpdates))
    _ = add("Quit Ripple", #selector(quit))
  }
  @objc func checkForUpdates() {
    if !NSWorkspace.shared.open(URL(string: "https://github.com/hxr4/ripple/releases")!) {
      notice("Could not open the Ripple releases page in your browser.")
    }
  }
  @objc func privacy() {
    NSWorkspace.shared.open(
      URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Pasteboard")!)
  }
  @objc func openMenu() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { self.show() } }
  @objc func pause() {
    cancelSecure()
    hide()
    h.setCapture(automatic: h.automatic, paused: !h.paused)
    status.button?.appearsDisabled = h.paused
    register()
    startPolling()
  }
  @objc func showPrivacyPolicy() {
    if let url = Bundle.main.url(forResource: "PRIVACY", withExtension: "txt") {
      NSWorkspace.shared.open(url)
    }
  }
  @objc func lockChanged(_ event: Notification) {
    if event.name.rawValue == "com.apple.screenIsLocked" {
      cancelSecure()
      hide()
      h.suspend("lock")
    } else {
      h.resume("lock")
    }
    register()
    startPolling()
  }
  @objc func sessionChanged(_ notification: Notification) {
    cancelSecure()
    switch notification.name {
    case NSWorkspace.willSleepNotification:
      hide()
      h.suspend("system")
    case NSWorkspace.screensDidSleepNotification:
      hide()
      h.suspend("display")
    case NSWorkspace.sessionDidResignActiveNotification:
      hide()
      h.suspend("session")
    case NSWorkspace.didWakeNotification: h.resume("system")
    case NSWorkspace.screensDidWakeNotification: h.resume("display")
    case NSWorkspace.sessionDidBecomeActiveNotification: h.resume("session")
    default: return
    }
    register()
    startPolling()
  }
  @objc func togglePrivacy() { h.setPrivacy(!h.privacyOn) }
  @objc func toggleAutomatic() {
    h.setCapture(automatic: !h.automatic, paused: h.paused)
    startPolling()
  }
  func saveCurrent(formatted: Bool) {
    guard !h.paused else { return }
    if h.capture(manual: true, formatted: formatted) {
      h.query = ""
      h.switchTo(.history)
    } else if h.message != History.tooLarge {
      h.message = "Skipped sensitive, unsupported or unavailable clipboard content"
    }
  }
  @objc func clearHistory() {
    let a = NSAlert()
    a.messageText = "Clear all Ripple history?"
    a.informativeText =
      "This removes temporary pins and deletes permanent pins from disk. Your system clipboard and screenshot files will stay intact."
    a.addButton(withTitle: "Clear")
    a.addButton(withTitle: "Cancel")
    if a.runModal() == .alertFirstButtonReturn {
      hide()
      if !h.clear() {
        let failure = NSAlert()
        failure.messageText = "History was not cleared"
        failure.informativeText = h.message
        failure.runModal()
      } else {
        startPolling()
      }
    }
  }
  @objc func login() {
    do {
      if SMAppService.mainApp.status == .enabled {
        try SMAppService.mainApp.unregister()
      } else {
        try SMAppService.mainApp.register()
      }
      if SMAppService.mainApp.status == .requiresApproval {
        SMAppService.openSystemSettingsLoginItems()
      }
    } catch { NSAlert(error: error).runModal() }
  }
  @objc func quit() { NSApp.terminate(nil) }
  func windowDidResignKey(_ notification: Notification) { if !opening { hide() } }
  func dismiss() {
    guard !h.closing else { return }
    if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
      hide()
      return
    }
    h.closing = true
    let old = panel.contentView
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.13) {
      if self.panel.contentView === old { self.hide() }
    }
  }
  func hide() {
    shareWatch?.invalidate()
    shareWatch = nil
    h.closing = false
    if panel.isVisible { panel.orderOut(nil) }
    panel.contentView = nil
    h.endViewing()
  }
  func show() {
    guard secureDialog == nil, auth == nil, !h.suspended, !sharing else {
      NSSound.beep()
      return
    }
    if panel.isVisible {
      panel.makeKeyAndOrderFront(nil)
      return
    }
    opening = true
    defer { opening = false }
    target = NSWorkspace.shared.frontmostApplication
    h.switchTo(.history)
    h.ready = CGPreflightPostEventAccess()
    do {
      h.capture()
      h.beginViewing()
      if #available(macOS 15.4, *), NSPasteboard.general.accessBehavior == .alwaysDeny {
        h.message = "Allow clipboard access in System Settings"
      }
    }
    if !h.canCollect { h.message = "History paused • Check the Ripple menu for pin setup" }
    if h.paused { h.message = "Paused • Resume from the menu bar" }
    if hotKey == nil && !h.paused { h.message = "⌥V unavailable • Check Keyboard Shortcuts" }
    let view = NSHostingView(
      rootView: PickerView(
        h: h, choose: { [weak self] in self?.choose($0, $1, $2) },
        resize: { [weak self] in self?.fit($0) }))
    view.sizingOptions = []
    view.wantsLayer = true
    panel.contentView = view
    let screen =
      NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main!
    let f = screen.visibleFrame
    top = round(min(f.maxY - 8, max(f.minY + 510, f.maxY - f.height * 0.18)))
    let height = PickerView.height(h.rows.count, false)
    panel.setFrame(
      NSRect(x: round(f.midX - 318), y: top - height, width: 636, height: height), display: false)
    panel.makeKeyAndOrderFront(nil)
    shareWatch = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in
      self?.displayChanged()
    }
  }
  func fit(_ height: CGFloat) {
    guard panel.isVisible, !h.closing else { return }
    panel.setFrame(
      NSRect(x: panel.frame.minX, y: top - height, width: 636, height: height), display: true)
    panel.invalidateShadow()
  }
  func choose(_ c: Clip, _ copyOnly: Bool, _ plain: Bool = false) {
    guard !sharing else {
      hide()
      return
    }
    if let number = c.slot {
      if !copyOnly {
        pasteSlot(number)
      } else {
        h.message = "Permanent pins require Touch ID to paste"
      }
      return
    }
    guard h.write(c, plain: plain) else { return }
    let destination = target?.processIdentifier
    let pastedChange = h.count
    let epoch = h.sessionEpoch
    hide()
    guard !copyOnly, CGPreflightPostEventAccess() else { return }
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.07) {
      guard !self.sharing, !self.h.suspended, self.h.sessionEpoch == epoch,
        NSPasteboard.general.changeCount == pastedChange, destination != nil,
        NSWorkspace.shared.frontmostApplication?.processIdentifier == destination,
        !self.panel.isVisible
      else {
        NSSound.beep()
        return
      }
      let source = CGEventSource(stateID: .privateState)
      for down in [true, false] {
        let e = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: down)
        e?.flags = .maskCommand
        e?.post(tap: .cghidEventTap)
      }
    }
  }
  func handle(_ e: NSEvent) -> Bool {
    if h.pending != nil {
      if e.keyCode == 53 { h.pending = nil }
      return true
    }
    if h.editing != nil {
      switch e.keyCode {
      case 53:
        h.editing = nil
        h.draft = ""
      case 36, 76: h.finishRename()
      default: return false
      }
      return true
    }
    let flags = e.modifierFlags
    if e.keyCode == 53 {
      if h.expanded { h.expanded = false } else { dismiss() }
      return true
    }
    if h.closing { return true }
    if flags.contains(.command) {
      if let digit = Int(e.charactersIgnoringModifiers ?? ""), digit > 0 {
        let list = h.rows
        if digit <= list.count { choose(list[digit - 1], false) }
        return true
      }
      switch e.charactersIgnoringModifiers?.lowercased() {
      case "s": saveCurrent(formatted: flags.contains(.shift))
      case "r": if let c = h.current { h.beginRename(c) }
      case "y": if h.current != nil && h.current?.slot == nil { h.expanded.toggle() }
      case "v": panel.firstResponder?.tryToPerform(#selector(NSText.paste(_:)), with: nil)
      case "c":
        if let c = h.current {
          if flags.contains(.shift) && c.isImage {
            h.recognize(c) { [weak self] in self?.choose($0, true, true) }
          } else {
            choose(c, true, flags.contains(.shift))
          }
        }
      case "p": if let c = h.current { h.pin(c) }
      case "a": panel.firstResponder?.tryToPerform(#selector(NSText.selectAll(_:)), with: nil)
      default: if e.keyCode == 51 && h.current?.slot == nil { h.remove() } else { return false }
      }
      return true
    }
    switch e.keyCode {
    case 125, 126:
      let n = h.rows.count
      if n > 0 { h.selection = (h.selection + (e.keyCode == 125 ? 1 : n - 1)) % n }
    case 48:
      let tabs = SectionKind.allCases
      let i = tabs.firstIndex(of: h.tab)!
      h.switchTo(tabs[(i + (flags.contains(.shift) ? tabs.count - 1 : 1)) % tabs.count])
    case 36, 76: if let c = h.current { choose(c, false, flags.contains(.shift)) }
    default: return false
    }
    return true
  }
}
app.setActivationPolicy(.accessory)
app.delegate = controller
app.run()
