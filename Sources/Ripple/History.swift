import AppKit
import CryptoKit
import ImageIO
import LocalAuthentication
import SwiftUI
import Vision

func thumbnail(_ source: CGImageSource?, size: Int = 160) -> NSImage? {
  guard let source,
    let cg = CGImageSourceCreateThumbnailAtIndex(
      source, 0,
      [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: size,
      ] as CFDictionary)
  else { return nil }
  return NSImage(cgImage: cg, size: .zero)
}

struct Clip: Identifiable {
  var id: String
  var title: String
  var origin: String
  var date = Date()
  var data: Data?
  var type: NSPasteboard.PasteboardType = .string
  var file: URL?
  var preview: NSImage?
  var pinKind: PinKind = .none
  var pinned: Bool { pinKind != .none }
  var rich: Data?
  var richType: NSPasteboard.PasteboardType = .rtf
  var alias: String?
  var slot: Int?
  var label: String { alias ?? title }
  var isImage: Bool { type != .string }
  var size: Int { (data?.count ?? 0) + title.utf8.count + (rich?.count ?? 0) }
  var symbol: String {
    if slot != nil { return "touchid" }
    return title.hasPrefix("https://") || title.hasPrefix("http://") ? "link" : "text.alignleft"
  }
  static func digest(_ data: Data) -> String { Data(SHA256.hash(data: data)).base64EncodedString() }
}

extension Clip {
  static let syntax = try! NSRegularExpression(
    pattern:
      #"(?m)^\s*(?:(?:import|func|def|let|var|const|class|enum|struct|export|return|from|SELECT|INSERT|CREATE|UPDATE|async|await|sudo|git|npm|pip|brew|curl|echo|cd|python3?|cargo|docker|swift|go|yarn|pnpm|npx)\s+|#!|//|\$ |</?\w+[^>]*>|[\[{]\s*"|[.\w]+\s*(?:=\s*[^=]|\([^)]*\)))|=>|::\w|\w+\s*\{\s*\w+\s*:"#
  )
  var code: Bool {
    guard !isImage, symbol != "link" else { return false }
    let sample = String(title.prefix(512))
    return Self.syntax.firstMatch(in: sample, range: NSRange(sample.startIndex..., in: sample))
      != nil
  }
}

enum SectionKind: String, CaseIterable {
  case history = "History"
  case code = "Code"
  case images = "Images"
  case shots = "Screenshots"
  case pins = "Pinned"
  var icon: String {
    switch self {
    case .history: return "clock"
    case .code: return "chevron.left.forwardslash.chevron.right"
    case .images: return "photo"
    case .shots: return "viewfinder"
    case .pins: return "pin"
    }
  }
}

final class History: ObservableObject {
  @Published private(set) var items = [Clip]() { didSet { cachedRows = nil } }
  @Published var shots = [Clip]() { didSet { cachedRows = nil } }
  @Published var tab = SectionKind.history { didSet { cachedRows = nil } }
  @Published var query = "" { didSet { cachedRows = nil } }
  @Published var selection = 0
  @Published var message = ""
  static let tooLarge = "Too large to save (64 KB limit)"
  private var oversizedChange: Int?
  @Published var expanded = false
  @Published var recognizing = false
  @Published var closing = false
  @Published var ready = false
  @Published var loading = false
  @Published private(set) var automatic: Bool
  private let preferences: UserDefaults
  private var vault = SessionVault()
  private var viewing = false
  private let persistence: PermanentPins
  private var loaded = false
  @Published private(set) var privacyOn = true
  static let durations = [5, 15, 30, 60]
  static func durationLabel(_ minutes: Int) -> String {
    minutes == 60 ? "1 hour" : "\(minutes) minutes"
  }
  var privacyMinutes: Int {
    guard let minutes = preferences.object(forKey: "privacyMinutes") as? Int,
      Self.durations.contains(minutes)
    else { return 15 }
    return minutes
  }
  var privacyDescription: String {
    "for " + Self.durationLabel(privacyMinutes)
  }
  func setPrivacyMinutes(_ minutes: Int, board: NSPasteboard = .general) {
    guard Self.durations.contains(minutes) else { return }
    preferences.set(minutes, forKey: "privacyMinutes")
    if !privacyOn { setPrivacy(false, board: board) }
    objectWillChange.send()
  }
  private var deadline: ContinuousClock.Instant?
  private var reset: Timer?
  func setPrivacy(
    _ enabled: Bool, board: NSPasteboard = .general, now: ContinuousClock.Instant = .now
  ) {
    reset?.invalidate()
    reset = nil
    let seconds = privacyMinutes * 60
    let on = enabled || suspended || shielded
    deadline = on ? nil : now.advanced(by: .seconds(seconds))
    privacyOn = on
    sessionEpoch += 1
    count = board.changeCount
    if deadline != nil {
      let timer = Timer(timeInterval: Double(seconds), repeats: false) { [weak self] _ in
        self?.setPrivacy(true, board: board)
      }
      reset = timer
      RunLoop.main.add(timer, forMode: .common)
    }
  }
  func checkPrivacy(now: ContinuousClock.Instant = .now, board: NSPasteboard = .general) {
    if let deadline, now >= deadline { setPrivacy(true, board: board) }
  }
  private var filtering: Bool { privacyOn || deadline.map { ContinuousClock.now >= $0 } == true }

  // Only the macOS authorization is reused. Each delivery opens one sealed payload.
  static let pinDurations = [-1, 5, 15, 30, 60, 0]
  static func pinDurationLabel(_ minutes: Int) -> String {
    minutes == -1 ? "Every paste" : minutes == 0 ? "Until lock or quit" : durationLabel(minutes)
  }
  var pinMinutes: Int {
    guard let minutes = preferences.object(forKey: "pinMinutes") as? Int,
      Self.pinDurations.contains(minutes)
    else { return -1 }
    return minutes
  }
  private var sessionContext: LAContext?
  private var sessionDeadline: ContinuousClock.Instant?
  private var lockTimer: Timer?
  @Published private(set) var pinsUnlocked = false
  func setPinMinutes(_ minutes: Int) {
    guard Self.pinDurations.contains(minutes) else { return }
    lockPins()
    preferences.set(minutes, forKey: "pinMinutes")
    sessionEpoch += 1
  }
  func lockPins() {
    lockTimer?.invalidate()
    lockTimer = nil
    sessionDeadline = nil
    sessionContext?.invalidate()
    sessionContext = nil
    if pinsUnlocked { pinsUnlocked = false }
  }
  func rememberAuthorization(_ context: LAContext, now: ContinuousClock.Instant = .now) {
    let minutes = pinMinutes
    guard minutes >= 0, !suspended, !shielded, !paused, canCollect else { return }
    lockPins()
    context.interactionNotAllowed = true
    sessionContext = context
    if minutes > 0 {
      sessionDeadline = now.advanced(by: .seconds(minutes * 60))
      let timer = Timer(timeInterval: Double(minutes * 60), repeats: false) { [weak self] _ in
        self?.lockPins()
      }
      lockTimer = timer
      RunLoop.main.add(timer, forMode: .common)
    }
    pinsUnlocked = true
  }
  func authorization(now: ContinuousClock.Instant = .now) -> LAContext? {
    guard let sessionContext else { return nil }
    if suspended || paused || shielded || pinMinutes < 0
      || sessionDeadline.map({ now >= $0 }) == true
    {
      lockPins()
      return nil
    }
    return sessionContext
  }

  private(set) var slots = [PermanentPins.Slot]()
  private(set) var legacy = false
  var pinsChanged: (() -> Void)?
  struct Pending {
    let id: String
    let deleting: Bool
  }
  @Published var pending: Pending?
  func confirmAction() {
    guard let request = pending else { return }
    pending = nil
    guard let c = (items + shots).first(where: { $0.id == request.id }) else {
      message = "Selection no longer available"
      return
    }
    if request.deleting && c.slot != nil {
      remove(c)
    } else if !request.deleting && c.slot == nil {
      setPin(c, .permanent)
    }
  }
  @Published var editing: String?
  @Published var draft = ""
  @Published var shortcuts = Set<Int>()
  private var deviceIndex: PermanentPins.DeviceIndex?
  private var comparisonKey: SymmetricKey?
  private(set) var unavailable = false
  var canCollect: Bool { loaded && !legacy && !unavailable }
  var excludedApps: [String] {
    get { preferences.stringArray(forKey: "excludedApps") ?? [] }
    set { preferences.set(Array(Set(newValue)).sorted(), forKey: "excludedApps") }
  }
  func toggleExcluded(_ bundle: String, board: NSPasteboard = .general) {
    let id = bundle.lowercased()
    excludedApps =
      excludedApps.contains(id) ? excludedApps.filter { $0 != id } : excludedApps + [id]
    count = board.changeCount
    sessionEpoch += 1
  }
  func excluded(_ bundle: String?) -> Bool {
    Privacy.blockedSource(bundle) || bundle.map { excludedApps.contains($0.lowercased()) } == true
  }
  func protects(_ id: String) -> Bool {
    guard !slots.isEmpty else { return false }
    guard let comparisonKey else { return true }
    let tag = PermanentPins.tag(id, using: comparisonKey)
    return slots.contains { $0.match == tag }
  }
  func restorePins() {
    guard !loaded else { return }
    do {
      let (saved, device) = try persistence.read()
      guard saved.allSatisfy(\.indexed) else { throw PermanentPins.Failure.legacy }
      let indexKey = try device?.comparisonKey()
      var candidate = vault
      try candidate.reserve(saved)
      slots = saved
      deviceIndex = device
      comparisonKey = indexKey
      vault = candidate
      loaded = true
      legacy = false
      unavailable = false
      pinsChanged?()
    } catch PermanentPins.Failure.legacy {
      legacy = true
      unavailable = false
      message = "History paused • Upgrade pins from the Ripple menu"
    } catch {
      unavailable = true
      message = "History paused • Check Keychain and reopen Ripple"
    }
  }
  func upgrade(using context: LAContext, board: NSPasteboard = .general, allowed: () -> Bool) throws
  {
    guard legacy, !loaded else { return }
    try persistence.migrate(using: context, stillAllowed: allowed)
    restorePins()
    guard canCollect else { throw PermanentPins.Failure.unavailable }
    count = board.changeCount
  }
  private func refresh() {
    if viewing { items = vault.open(reusing: items) + slots.map(\.placeholder) }
  }
  var storedCount: Int { vault.count + slots.count }
  private(set) var suspensions = Set<String>()
  var suspended: Bool { !suspensions.isEmpty }
  private(set) var sessionEpoch = 0

  init(
    preferences: UserDefaults = .standard, board: NSPasteboard = .general,
    persistence: PermanentPins = .local
  ) {
    self.persistence = persistence
    self.preferences = preferences
    if (preferences.object(forKey: "privacyMinutes") as? Int) == 0 {
      preferences.set(15, forKey: "privacyMinutes")
    }
    automatic = preferences.object(forKey: "filteredAutomaticText") as? Bool ?? true
    paused = preferences.bool(forKey: "capturePaused")
    count = board.changeCount
  }

  func beginViewing() {
    guard !suspended, !shielded else { return }
    restorePins()
    guard !suspended else { return }
    expire()
    viewing = true
    refresh()
  }
  func endViewing() {
    editing = nil
    draft = ""
    pending = nil
    viewing = false
    items.removeAll()
    releaseShots()
    query = ""
    message = ""
    expanded = false
    selection = 0
  }
  func suspend(_ reason: String, board: NSPasteboard = .general) {
    lockPins()
    oversizedChange = nil
    suspensions.insert(reason)
    endViewing()
    setPrivacy(true, board: board)
    vault.discardUnpinned()
  }
  func resume(_ reason: String, board: NSPasteboard = .general) {
    guard suspensions.remove(reason) != nil else { return }
    count = board.changeCount
    sessionEpoch += 1
  }
  private(set) var shielded = false
  func setShield(_ value: Bool, board: NSPasteboard = .general) {
    guard value != shielded else { return }
    lockPins()
    shielded = value
    setPrivacy(true, board: board)
    endViewing()
  }
  private(set) var paused = false
  static let intervals = [15, 60, 360, 1440, 0]
  var retention: Int {
    get {
      let v = preferences.object(forKey: "retentionMinutes") as? Int ?? 60
      return Self.intervals.contains(v) ? v : 60
    }
    set {
      guard Self.intervals.contains(newValue) else { return }
      preferences.set(newValue, forKey: "retentionMinutes")
      expire()
    }
  }

  func setCapture(automatic: Bool, paused: Bool, board: NSPasteboard = .general) {
    sessionEpoch += 1
    preferences.set(automatic, forKey: "filteredAutomaticText")
    preferences.set(paused, forKey: "capturePaused")
    self.automatic = automatic
    if paused { lockPins() }
    self.paused = paused
    count = board.changeCount
  }
  @discardableResult func clear(_ board: NSPasteboard = .general) -> Bool {
    lockPins()
    do { try persistence.save([]) } catch {
      message = "Could not delete the permanent pin file."
      return false
    }
    loaded = true
    sessionEpoch += 1
    slots = []
    deviceIndex = nil
    comparisonKey = nil
    unavailable = false
    legacy = false
    pinsChanged?()
    oversizedChange = nil
    vault = SessionVault()
    releaseShots()
    items.removeAll()
    selection = 0
    query = ""
    message = ""
    expanded = false
    count = board.changeCount
    return true
  }
  func expire(now: Date = Date()) {
    guard retention > 0 else { return }
    let cutoff = now.addingTimeInterval(-Double(retention * 60))
    vault.expire(before: cutoff)
    guard items.contains(where: { !$0.pinned && $0.date <= cutoff }) else { return }
    items.removeAll { !$0.pinned && $0.date <= cutoff }
    expanded = false
    selection = 0
  }
  var count: Int
  var generation = 0
  let limit = SessionVault.limit
  private var cachedRows: [Clip]?
  var rows: [Clip] {
    guard viewing else { return [] }
    if let cachedRows { return cachedRows }
    let source: [Clip]
    switch tab {
    case .history: source = items
    case .code: source = items.filter(\.code)
    case .images: source = items.filter(\.isImage)
    case .shots: source = shots
    case .pins: source = slots.map(\.placeholder) + items.filter { $0.pinKind == .temporary }
    }
    let result = ClipSearch.match(source, query: query)
    cachedRows = result
    return result
  }
  var current: Clip? {
    let r = rows
    return r.indices.contains(selection) ? r[selection] : nil
  }
  private func insert(_ value: Clip) -> Bool {
    guard !protects(value.id), vault.add(value) else { return false }
    if viewing {
      refresh()
      selection = 0
    }
    return true
  }

  func toolOutput(_ tool: DeveloperTool, for c: Clip) -> Clip? {
    guard !suspended, c.slot == nil, !c.isImage, items.contains(where: { $0.id == c.id }),
      let result = tool.transform(c.title), !result.isEmpty
    else {
      message = "Invalid input for this tool"
      return nil
    }
    let id = Clip.digest(Data(result.utf8))
    guard !protects(id),
      !filtering
        || (!Privacy.sensitive(c.title, explicitOutput: true)
          && !Privacy.sensitive(result, explicitOutput: true))
    else {
      message = "Potentially sensitive result skipped"
      return nil
    }
    return Clip(id: id, title: result, origin: "Developer Tools")
  }
  func beginRename(_ c: Clip) {
    guard c.file == nil else { return }
    expanded = false
    draft = c.alias ?? ""
    editing = c.id
  }
  func finishRename() {
    guard let id = editing, var c = items.first(where: { $0.id == id }) else {
      editing = nil
      draft = ""
      return
    }
    let text = String(draft.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
    editing = nil
    draft = ""
    guard text.isEmpty || (!Privacy.sensitive(text) && !protects(Clip.digest(Data(text.utf8))))
    else {
      message = "Use a non-sensitive name"
      return
    }
    c.alias = text.isEmpty ? nil : text
    if let i = slots.firstIndex(where: { $0.id == id }) {
      var next = slots
      next[i].alias = c.alias
      do {
        try persistence.save(next, device: deviceIndex)
        slots = next
      } catch {
        message = "Could not save name"
        return
      }
    } else {
      var updated = vault
      updated.remove(c.id)
      guard updated.add(c) else {
        message = "Rename failed"
        return
      }
      vault = updated
    }
    message = ""
    refresh()
    selection = rows.firstIndex(where: { $0.id == id }) ?? 0
  }
  func pin(_ c: Clip) { if c.slot == nil { setPin(c, c.pinned ? .none : .temporary) } }
  func createSecret(_ text: String, name: String) throws {
    guard canCollect, !shielded, !suspended, !text.isEmpty, text.utf8.count <= 65536 else {
      throw PermanentPins.Failure.unavailable
    }
    let label = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
    guard
      label.isEmpty
        || (label != text && !Privacy.sensitive(label) && !protects(Clip.digest(Data(label.utf8))))
    else { throw PermanentPins.Failure.malformed }
    let c = Clip(
      id: Clip.digest(Data(text.utf8)), title: text, origin: "Secure entry", pinKind: .permanent,
      alias: label.isEmpty ? nil : label)
    var candidate = vault
    try savePermanent(c, into: &candidate)
    vault = candidate
    refresh()
  }
  private func savePermanent(_ value: Clip, into candidate: inout SessionVault) throws {
    guard canCollect, !protects(value.id) else { throw PermanentPins.Failure.unavailable }
    guard let number = (1...80).first(where: { n in !slots.contains { $0.number == n } }),
      value.size <= limit / 2
    else { throw PermanentPins.Failure.limit }
    var slot = try PermanentPins.Slot(value, number: number)
    guard slots.isEmpty || deviceIndex != nil else { throw PermanentPins.Failure.unavailable }
    let device = try deviceIndex ?? PermanentPins.DeviceIndex()
    let indexKey = try comparisonKey ?? device.comparisonKey()
    slot.index(value, using: indexKey)
    let next = (slots + [slot]).sorted { $0.number < $1.number }
    candidate.remove(value.id)
    try candidate.reserve(next)
    guard !suspended else { throw PermanentPins.Failure.unavailable }
    try persistence.save(next, device: device)
    lockPins()
    deviceIndex = device
    comparisonKey = indexKey
    slots = next
    pinsChanged?()
  }
  func setPin(_ c: Clip, _ kind: PinKind) {
    guard !suspended, c.slot == nil,
      var value = (c.file == nil ? items.first(where: { $0.id == c.id }) : materialize(c)),
      value.pinKind != kind, !protects(value.id)
    else { return }
    var candidate = vault
    if c.file != nil { value.date = Date() }
    value.pinKind = kind
    do {
      if kind == .permanent {
        try savePermanent(value, into: &candidate)
      } else if c.file != nil {
        guard candidate.add(value) else { throw PermanentPins.Failure.limit }
      } else {
        guard candidate.setPin(value.id, kind) else { throw PermanentPins.Failure.limit }
      }
      vault = candidate
      refresh()
      expanded = false
      message = kind == .permanent ? "Saved • Touch ID required to paste" : ""
      selection = max(0, min(selection, rows.count - 1))
    } catch PermanentPins.Failure.limit {
      message = "Limit reached • 80 items or 20 MiB of pins"
    } catch { message = "Pin unchanged. Check Touch ID, Keychain and disk space." }
  }
  func remove(_ selected: Clip? = nil) {
    guard let c = selected ?? current, c.file == nil, items.contains(where: { $0.id == c.id })
    else { return }
    if c.slot != nil {
      let next = slots.filter { $0.id != c.id }
      do {
        try persistence.save(next, device: deviceIndex)
        try vault.reserve(next)
      } catch {
        message = "Could not remove pin"
        return
      }
      slots = next
      lockPins()
      if slots.isEmpty { deviceIndex = nil; comparisonKey = nil }
      pinsChanged?()
    } else {
      vault.remove(c.id)
    }
    items.removeAll { $0.id == c.id }
    expanded = false
    selection = max(0, min(selection, rows.count - 1))
  }
  /// Only an explicit save may retain an image or a formatted representation.
  @discardableResult
  func capture(_ pb: NSPasteboard = .general, manual: Bool = false, formatted: Bool = false) -> Bool
  {
    checkPrivacy(board: pb)
    if !loaded && !legacy && !unavailable { restorePins() }
    guard canCollect, !shielded, !paused, !suspended, manual || automatic else { return false }
    let n = pb.changeCount
    guard manual || n != count else {
      if oversizedChange == n && message.isEmpty && !viewing { message = Self.tooLarge }
      return false
    }
    oversizedChange = nil
    if message == Self.tooLarge { message = "" }
    count = n
    // A permission sheet or a lazy pasteboard provider may re-enter the main loop.
    let captureGeneration = generation
    let startingEpoch = sessionEpoch
    func stillAllowed() -> Bool {
      startingEpoch == sessionEpoch && !suspended && n == pb.changeCount && !paused
        && (manual || automatic) && captureGeneration == generation
    }
    let app = NSWorkspace.shared.frontmostApplication
    guard !excluded(app?.bundleIdentifier),
      let types = pb.types, !Privacy.blockedTypes(types),
      let entries = pb.pasteboardItems, entries.count == 1,
      let entry = entries.first, !Privacy.blockedTypes(entry.types),
      stillAllowed()
    else { return false }
    if types.contains(Privacy.sourceType) || entry.types.contains(Privacy.sourceType) {
      guard let source = entry.string(forType: Privacy.sourceType), !excluded(source)
      else { return false }
    }
    guard stillAllowed() else { return false }
    let origin = app?.localizedName ?? "Clipboard"
    let text = entry.string(forType: .string)
    if entry.types.contains(.string) && text == nil { return false }
    func rejectOversize() -> Bool {
      if stillAllowed() {
        oversizedChange = n
        message = Self.tooLarge
      }
      return false
    }
    if let text, text.utf8.count > 65536 { return rejectOversize() }
    if let text, text.isEmpty || (filtering && Privacy.sensitive(text)) {
      return false
    }
    if let type = entry.availableType(from: [.png, .tiff]) {
      guard manual, let data = entry.data(forType: type), data.count <= limit / 2,
        let source = CGImageSourceCreateWithData(data as CFData, nil),
        let preview = thumbnail(source), stillAllowed()
      else { return false }
      let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
      let width = properties?[kCGImagePropertyPixelWidth] as? Int ?? 0
      let height = properties?[kCGImagePropertyPixelHeight] as? Int ?? 0
      return insert(
        Clip(
          id: "img" + Clip.digest(data), title: "Image  ·  \(width) × \(height)", origin: origin,
          data: data, type: type, preview: preview))
    } else {
      guard let text else { return false }
      var clip = Clip(id: Clip.digest(Data(text.utf8)), title: text, origin: origin)
      if manual && formatted, let format = entry.availableType(from: [.rtf, .html]) {
        guard let bytes = entry.data(forType: format) else { return false }
        guard bytes.count <= 65536 else { return rejectOversize() }
        guard let raw = String(data: bytes, encoding: .utf8),
          !filtering || !Privacy.sensitive(raw)
        else { return false }
        clip.richType = format
        clip.rich = bytes
      }
      guard stillAllowed() else { return false }
      return insert(clip)
    }
  }
  private func materialize(_ c: Clip) -> Clip? {
    var value = c
    if let url = c.file {
      guard (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == false,
        let data = try? Data(contentsOf: url),
        let source = CGImageSourceCreateWithData(data as CFData, nil),
        let format = CGImageSourceGetType(source)
      else {
        message = "Can't read screenshot"
        return nil
      }
      value.type = .init(format as String)
      value.data = data
      if value.type != .png && value.type != .tiff {
        guard let image = NSImage(data: data), let tiff = image.tiffRepresentation else {
          return nil
        }
        value.type = .tiff
        value.data = tiff
      }
      value.file = nil
      value.id = "img" + Clip.digest(value.data!)
    }
    return value
  }
  func write(_ c: Clip, plain: Bool = false, to pb: NSPasteboard = .general) -> Bool {
    guard !shielded, !suspended else { return false }
    guard c.pinKind != .permanent, !protects(c.id),
      let value = materialize(c), !protects(value.id)
    else { return false }
    pb.clearContents()
    let ok =
      value.data.map { pb.setData($0, forType: value.type) }
      ?? pb.setString(value.title, forType: .string)
    if ok && !plain, let rich = value.rich { pb.setData(rich, forType: value.richType) }
    count = pb.changeCount
    // Do not import output. A screenshot or OCR result may contain credentials.
    // Reordering existing clips preserves their original expiry time.
    if ok { vault.promote(c.id) }
    if ok, let i = items.firstIndex(where: { $0.id == c.id }), i > 0 {
      let previous = items.remove(at: i)
      items.insert(previous, at: 0)
    }
    if !ok { message = "Clipboard unavailable" }
    return ok
  }
  func switchTo(_ t: SectionKind) {
    expanded = false
    if tab == .shots && t != .shots { releaseShots() }
    tab = t
    selection = 0
    message = ""
    if t == .shots { loadShots() }
  }
  func recognize(_ c: Clip, completion: @escaping (Clip) -> Void) {
    guard c.isImage, !recognizing else { return }
    recognizing = true
    let token = generation
    message = "Reading text on this Mac…"
    DispatchQueue.global(qos: .userInitiated).async {
      let request = VNRecognizeTextRequest()
      request.recognitionLevel = .fast
      request.usesLanguageCorrection = false
      if let url = c.file {
        try? VNImageRequestHandler(url: url).perform([request])
      } else if let data = c.data {
        try? VNImageRequestHandler(data: data).perform([request])
      }
      let result = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }.joined(
        separator: "\n")
      DispatchQueue.main.async {
        self.recognizing = false
        guard token == self.generation, self.current?.id == c.id else {
          if self.message == "Reading text on this Mac…" { self.message = "" }
          return
        }
        guard !result.isEmpty else {
          self.message = "No readable text found"
          return
        }
        guard !self.filtering || !Privacy.sensitive(result) else {
          self.message = "Potentially sensitive text skipped"
          return
        }
        self.message = ""
        completion(Clip(id: Clip.digest(Data(result.utf8)), title: result, origin: "Image text"))
      }
    }
  }
  func releaseShots() {
    generation += 1
    shots = []
    loading = false
  }
  func loadShots() {
    releaseShots()
    loading = true
    let token = generation
    let folder =
      (UserDefaults.standard.persistentDomain(forName: "com.apple.screencapture")?["location"]
        as? String) ?? "~/Desktop"
    let dir = URL(fileURLWithPath: (folder as NSString).expandingTildeInPath)
    DispatchQueue.global(qos: .userInitiated).async {
      let urls = try? FileManager.default.contentsOfDirectory(
        at: dir, includingPropertiesForKeys: [.contentModificationDateKey],
        options: .skipsHiddenFiles)
      let list = (urls ?? []).compactMap { url -> (URL, Date)? in
        guard
          ["png", "jpg", "jpeg", "heic", "tiff", "tif"].contains(url.pathExtension.lowercased())
        else { return nil }
        guard let info = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey]),
          info.isRegularFile == true, info.isSymbolicLink == false
        else { return nil }
        let name = url.lastPathComponent.lowercased()
        guard
          name.hasPrefix("screenshot") || name.hasPrefix("screen shot")
            || getxattr(url.path, "com.apple.metadata:kMDItemIsScreenCapture", nil, 0, 0, 0) > 0
        else { return nil }
        return (
          url,
          (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
            ?? .distantPast
        )
      }.sorted { $0.1 > $1.1 }.prefix(24)
      for (url, date) in list {
        guard DispatchQueue.main.sync(execute: { self.generation == token }) else { return }
        autoreleasepool {
          guard let preview = thumbnail(CGImageSourceCreateWithURL(url as CFURL, nil)) else {
            return
          }
          let c = Clip(
            id: url.path, title: url.deletingPathExtension().lastPathComponent,
            origin: "Screenshot", date: date, type: .png, file: url, preview: preview)
          DispatchQueue.main.async { if self.generation == token { self.shots.append(c) } }
        }
      }
      DispatchQueue.main.async {
        if self.generation == token {
          self.loading = false
          if urls == nil { self.message = "Allow folder access for \(dir.lastPathComponent)" }
        }
      }
    }
  }
}
