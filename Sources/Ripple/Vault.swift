import AppKit
import CryptoKit
import ImageIO

/// In-memory history. Only PermanentPins handles persistence.
/// Plaintext is materialized for the open picker, then its model is released.
struct SessionVault {
  struct Payload: Codable {
    let title: String
    let alias: String?
    let origin: String
    let data: Data?
    let type: String
    let rich: Data?
    let richType: String
    let id: String
    init(_ clip: Clip) {
      title = clip.title
      alias = clip.alias
      origin = clip.origin
      data = clip.data
      type = clip.type.rawValue
      rich = clip.rich
      richType = clip.richType.rawValue
      id = clip.id
    }
    func clip(date: Date, pin: PinKind, cached: NSImage? = nil) -> Clip {
      let preview =
        cached ?? data.flatMap { thumbnail(CGImageSourceCreateWithData($0 as CFData, nil)) }
      return Clip(
        id: id, title: title, origin: origin, date: date, data: data, type: .init(type),
        preview: preview, pinKind: pin, rich: rich, richType: .init(richType), alias: alias)
    }
  }
  private struct Entry {
    let index: Data
    let box: AES.GCM.SealedBox
    let size: Int
    let date: Date
    var pin: PinKind
    var pinned: Bool { pin != .none }
  }
  private var entries: [Entry] = []
  private let encryptionKey = SymmetricKey(size: .bits256)
  private let indexKey = SymmetricKey(size: .bits256)
  static let limit = 40 * 1024 * 1024
  var reservedCount = 0
  var reservedBytes = 0
  var pinBytes: Int { entries.filter(\.pinned).reduce(0) { $0 + $1.size } }
  mutating func reserve(_ slots: [PermanentPins.Slot]) throws {
    reservedCount = slots.count
    reservedBytes = slots.reduce(0) { $0 + $1.size }
    guard reservedBytes + pinBytes <= Self.limit / 2 else { throw PermanentPins.Failure.limit }
    var bytes = entries.reduce(0) { $0 + $1.size }
    while entries.count + reservedCount > 80 || bytes + reservedBytes > Self.limit {
      guard let i = entries.lastIndex(where: { !$0.pinned }) else {
        throw PermanentPins.Failure.limit
      }
      bytes -= entries.remove(at: i).size
    }
  }
  var count: Int { entries.count }

  private func index(_ id: String) -> Data {
    Data(HMAC<SHA256>.authenticationCode(for: Data(id.utf8), using: indexKey))
  }

  mutating func add(_ clip: Clip) -> Bool {
    let tag = index(clip.id)
    let existing = entries.first { $0.index == tag }?.pin ?? .none
    if existing == .permanent {
      promote(clip.id)
      return true
    }
    var updated = clip
    if updated.alias == nil, let old = entries.first(where: { $0.index == tag }),
      let bytes = try? AES.GCM.open(old.box, using: encryptionKey, authenticating: tag),
      let value = try? PropertyListDecoder().decode(Payload.self, from: bytes)
    {
      updated.alias = value.alias
    }
    let payload = Payload(updated)
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    guard let data = try? encoder.encode(payload),
      let box = try? AES.GCM.seal(data, using: encryptionKey, authenticating: tag)
    else { return false }
    let kind = clip.pinned ? clip.pinKind : existing
    var list = entries.filter { $0.index != tag }
    if kind != .none
      && list.filter(\.pinned).reduce(0, { $0 + $1.size }) + reservedBytes + clip.size > Self.limit
        / 2
    {
      return false
    }
    list.insert(
      Entry(index: tag, box: box, size: clip.size, date: clip.date, pin: kind), at: 0)
    var bytes = list.reduce(0) { $0 + $1.size }
    while list.count + reservedCount > 80 || bytes + reservedBytes > Self.limit {
      guard let i = list.lastIndex(where: { !$0.pinned }), i != 0 else { return false }
      bytes -= list.remove(at: i).size
    }
    entries = list
    return true
  }
  func open(reusing clips: [Clip] = []) -> [Clip] {
    let thumbnails = Dictionary(
      uniqueKeysWithValues: clips.compactMap { c in c.preview.map { (c.id, $0) } })
    return entries.compactMap { entry in
      autoreleasepool {
        guard
          let bytes = try? AES.GCM.open(
            entry.box, using: encryptionKey, authenticating: entry.index),
          let value = try? PropertyListDecoder().decode(Payload.self, from: bytes)
        else { return nil }
        return value.clip(date: entry.date, pin: entry.pin, cached: thumbnails[value.id])
      }
    }
  }
  mutating func setPin(_ id: String, _ pin: PinKind) -> Bool {
    let tag = index(id)
    guard let i = entries.firstIndex(where: { $0.index == tag }) else { return false }
    if pin != .none && !entries[i].pinned
      && entries.filter(\.pinned).reduce(0, { $0 + $1.size }) + reservedBytes + entries[i].size
        > Self.limit / 2
    {
      return false
    }
    entries[i].pin = pin
    return true
  }
  mutating func remove(_ id: String) {
    let tag = index(id)
    entries.removeAll { $0.index == tag }
  }
  mutating func promote(_ id: String) {
    let tag = index(id)
    if let i = entries.firstIndex(where: { $0.index == tag }), i > 0 {
      let e = entries.remove(at: i)
      entries.insert(e, at: 0)
    }
  }
  mutating func discardUnpinned() { entries.removeAll { !$0.pinned } }
  mutating func expire(before date: Date) { entries.removeAll { !$0.pinned && $0.date <= date } }
}
