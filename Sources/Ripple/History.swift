import AppKit
import CryptoKit
import ImageIO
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
  var pinned = false
  var rich: Data?
  var richType: NSPasteboard.PasteboardType = .rtf
  var isImage: Bool { type != .string }
  var size: Int { (data?.count ?? 0) + title.utf8.count + (rich?.count ?? 0) }
  var symbol: String {
    title.hasPrefix("https://") || title.hasPrefix("http://") ? "link" : "text.alignleft"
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
  @Published private(set) var items = [Clip]()
  @Published var shots = [Clip]()
  @Published var tab = SectionKind.history
  @Published var query = ""
  @Published var selection = 0
  @Published var message = ""
  @Published var expanded = false
  @Published var recognizing = false
  @Published var closing = false
  @Published var ready = false
  @Published var loading = false
  @Published private(set) var automatic: Bool
  private let preferences: UserDefaults
  private var vault = SessionVault()
  private var viewing = false
  var storedCount: Int { vault.count }
  private(set) var suspensions = Set<String>()
  var suspended: Bool { !suspensions.isEmpty }
  private(set) var sessionEpoch = 0

  init(preferences: UserDefaults = .standard, board: NSPasteboard = .general) {
    self.preferences = preferences
    automatic = preferences.object(forKey: "filteredAutomaticText") as? Bool ?? true
    paused = preferences.bool(forKey: "capturePaused")
    count = board.changeCount
  }

  func beginViewing() {
    guard !suspended else { return }
    expire()
    viewing = true
    items = vault.open()
  }
  func endViewing() {
    viewing = false
    items.removeAll()
    releaseShots()
    query = ""
    message = ""
    expanded = false
    selection = 0
  }
  func suspend(_ reason: String, board: NSPasteboard = .general) {
    suspensions.insert(reason)
    endViewing()
    clear(board)
  }
  func resume(_ reason: String, board: NSPasteboard = .general) {
    guard suspensions.remove(reason) != nil else { return }
    count = board.changeCount
    sessionEpoch += 1
  }
  private(set) var paused = false
  static let lifetime: TimeInterval = 3600

  func setCapture(automatic: Bool, paused: Bool, board: NSPasteboard = .general) {
    sessionEpoch += 1
    preferences.set(automatic, forKey: "filteredAutomaticText")
    preferences.set(paused, forKey: "capturePaused")
    self.automatic = automatic
    self.paused = paused
    count = board.changeCount
  }
  func clear(_ board: NSPasteboard = .general) {
    sessionEpoch += 1
    vault = SessionVault()
    releaseShots()
    items.removeAll()
    selection = 0
    query = ""
    message = ""
    expanded = false
    count = board.changeCount
  }
  func expire(now: Date = Date()) {
    let cutoff = now.addingTimeInterval(-Self.lifetime)
    vault.expire(before: cutoff)
    guard items.contains(where: { $0.date <= cutoff }) else { return }
    items.removeAll { $0.date <= cutoff }
    expanded = false
    selection = 0
  }
  var count: Int
  var generation = 0
  let limit = SessionVault.limit
  var rows: [Clip] {
    let source: [Clip]
    switch tab {
    case .history: source = items
    case .code: source = items.filter(\.code)
    case .images: source = items.filter(\.isImage)
    case .shots: source = shots
    case .pins: source = items.filter(\.pinned)
    }
    let words = query.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    guard !words.isEmpty else { return source }
    return source.filter { clip in
      words.allSatisfy {
        clip.origin.localizedCaseInsensitiveContains($0)
          || clip.title.localizedCaseInsensitiveContains($0)
      }
    }
  }
  var current: Clip? {
    let r = rows
    return r.indices.contains(selection) ? r[selection] : nil
  }
  private func insert(_ value: Clip) -> Bool {
    guard vault.add(value) else { return false }
    if viewing {
      items = vault.open()
      selection = 0
    }
    return true
  }
  func pin(_ c: Clip) {
    guard let i = items.firstIndex(where: { $0.id == c.id }) else { return }
    if !vault.togglePin(c.id) {
      message = "Pinned items are limited to 20 MB"
      return
    }
    items[i].pinned.toggle()
    selection = max(0, min(selection, rows.count - 1))
  }
  func remove() {
    guard let c = current, c.file == nil else { return }
    vault.remove(c.id)
    items.removeAll { $0.id == c.id }
    selection = max(0, min(selection, rows.count - 1))
  }
  /// Only an explicit save may retain an image or a formatted representation.
  @discardableResult
  func capture(_ pb: NSPasteboard = .general, manual: Bool = false, formatted: Bool = false) -> Bool
  {
    guard !paused, !suspended, manual || automatic else { return false }
    let n = pb.changeCount
    guard manual || n != count else { return false }
    count = n
    // A permission sheet or a lazy pasteboard provider may re-enter the main loop.
    let captureGeneration = generation
    let startingEpoch = sessionEpoch
    func stillAllowed() -> Bool {
      startingEpoch == sessionEpoch && !suspended && n == pb.changeCount && !paused
        && (manual || automatic) && captureGeneration == generation
    }
    let app = NSWorkspace.shared.frontmostApplication
    guard !Privacy.blockedSource(app?.bundleIdentifier),
      let types = pb.types, !Privacy.blockedTypes(types),
      let entries = pb.pasteboardItems, entries.count == 1,
      let entry = entries.first, !Privacy.blockedTypes(entry.types),
      stillAllowed()
    else { return false }
    if types.contains(Privacy.sourceType) || entry.types.contains(Privacy.sourceType) {
      guard let source = entry.string(forType: Privacy.sourceType), !Privacy.blockedSource(source)
      else { return false }
    }
    guard stillAllowed() else { return false }
    let origin = app?.localizedName ?? "Clipboard"
    let text = entry.string(forType: .string)
    if entry.types.contains(.string) && text == nil { return false }
    if let text, Privacy.sensitive(text) { return false }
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
        guard let bytes = entry.data(forType: format),
          bytes.count <= 65536, let raw = String(data: bytes, encoding: .utf8),
          !Privacy.sensitive(raw)
        else { return false }
        clip.richType = format
        clip.rich = bytes
      }
      guard stillAllowed() else { return false }
      return insert(clip)
    }
  }
  func write(_ c: Clip, plain: Bool = false, to pb: NSPasteboard = .general) -> Bool {
    guard !suspended else { return false }
    var value = c
    if let url = c.file {
      guard let data = try? Data(contentsOf: url),
        let source = CGImageSourceCreateWithData(data as CFData, nil),
        let format = CGImageSourceGetType(source)
      else {
        message = "Can't read screenshot"
        return false
      }
      value.type = .init(format as String)
      value.data = data
      if value.type != .png && value.type != .tiff {
        guard let image = NSImage(data: data), let tiff = image.tiffRepresentation else {
          return false
        }
        value.type = .tiff
        value.data = tiff
      }
      value.file = nil
      value.id = "img" + Clip.digest(value.data!)
    }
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
        guard !Privacy.sensitive(result) else {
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
