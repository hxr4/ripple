import AppKit
import CryptoKit
import ImageIO

/// The only long-lived clip store. No file, keychain item or persistent key.
/// Plaintext is materialized for the open picker, then its model is released.
struct SessionVault {
  private struct Payload: Codable {
    let title: String
    let origin: String
    let data: Data?
    let type: String
    let rich: Data?
    let richType: String
    let id: String
  }
  private struct Entry {
    let index: Data
    let box: AES.GCM.SealedBox
    let size: Int
    let date: Date
    var pinned: Bool
  }
  private var entries: [Entry] = []
  private let encryptionKey = SymmetricKey(size: .bits256)
  private let indexKey = SymmetricKey(size: .bits256)
  static let limit = 40 * 1024 * 1024
  var count: Int { entries.count }

  private func index(_ id: String) -> Data {
    Data(HMAC<SHA256>.authenticationCode(for: Data(id.utf8), using: indexKey))
  }

  mutating func add(_ clip: Clip) -> Bool {
    let payload = Payload(
      title: clip.title, origin: clip.origin, data: clip.data, type: clip.type.rawValue,
      rich: clip.rich, richType: clip.richType.rawValue, id: clip.id)
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    let tag = index(clip.id)
    guard let data = try? encoder.encode(payload),
      let box = try? AES.GCM.seal(data, using: encryptionKey, authenticating: tag)
    else { return false }
    let pinned = entries.first { $0.index == tag }?.pinned ?? false
    var list = entries.filter { $0.index != tag }
    if pinned && list.filter(\.pinned).reduce(0, { $0 + $1.size }) + clip.size > Self.limit / 2 {
      return false
    }
    list.insert(
      Entry(index: tag, box: box, size: clip.size, date: clip.date, pinned: pinned), at: 0)
    var bytes = list.reduce(0) { $0 + $1.size }
    while list.count > 80 || bytes > Self.limit {
      guard let i = list.lastIndex(where: { !$0.pinned }), i != 0 else { return false }
      bytes -= list.remove(at: i).size
    }
    entries = list
    return true
  }
  func open() -> [Clip] {
    entries.compactMap { entry in
      autoreleasepool {
        guard
          let bytes = try? AES.GCM.open(
            entry.box, using: encryptionKey, authenticating: entry.index),
          let value = try? PropertyListDecoder().decode(Payload.self, from: bytes)
        else { return nil }
        let preview = value.data.flatMap {
          thumbnail(CGImageSourceCreateWithData($0 as CFData, nil))
        }
        return Clip(
          id: value.id, title: value.title, origin: value.origin, date: entry.date,
          data: value.data, type: .init(value.type), preview: preview, pinned: entry.pinned,
          rich: value.rich, richType: .init(value.richType))
      }
    }
  }
  mutating func togglePin(_ id: String) -> Bool {
    let tag = index(id)
    guard let i = entries.firstIndex(where: { $0.index == tag }) else { return false }
    if !entries[i].pinned
      && entries.filter(\.pinned).reduce(0, { $0 + $1.size }) + entries[i].size > Self.limit / 2
    {
      return false
    }
    entries[i].pinned.toggle()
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
  mutating func expire(before date: Date) { entries.removeAll { $0.date <= date } }
}
