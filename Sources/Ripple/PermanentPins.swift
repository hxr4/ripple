import AppKit
import CryptoKit
import Security

enum PinKind { case none, temporary, permanent }

/// Only explicit permanent pins enter this store. The key is never in the file.
struct PermanentPins {
  enum Failure: Error { case keychain, malformed, limit }
  let file: URL
  let key: (_ mayCreate: Bool) throws -> SymmetricKey
  static var local: Self {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    return Self(
      file: base.appendingPathComponent("Ripple/permanent-pins-v1.bin"),
      key: { try keychainKey(create: $0) })
  }
  static func keychainKey(create: Bool, service: String = "local.hari.RippleClipboard.permanent.v1")
    throws -> SymmetricKey
  {
    let query: [CFString: Any] = [
      kSecClass: kSecClassGenericPassword, kSecAttrService: service,
      kSecAttrAccount: "Ripple permanent pins", kSecAttrSynchronizable: false,
    ]
    var search = query
    search[kSecReturnData] = true
    search[kSecMatchLimit] = kSecMatchLimitOne
    var result: CFTypeRef?
    let status = SecItemCopyMatching(search as CFDictionary, &result)
    if status == errSecSuccess, let bytes = result as? Data, bytes.count == 32 {
      return SymmetricKey(data: bytes)
    }
    guard create, status == errSecItemNotFound else { throw Failure.keychain }
    let secret = SymmetricKey(size: .bits256)
    var add = query
    add[kSecAttrLabel] = "Ripple permanent pins"
    add[kSecValueData] = secret.withUnsafeBytes { Data($0) }
    guard SecItemAdd(add as CFDictionary, nil) == errSecSuccess else { throw Failure.keychain }
    return secret
  }

  private static let context = Data("Ripple.permanent-pins.v1".utf8)
  private struct Record: Codable {
    var value: SessionVault.Payload
    var date: Date
  }
  func read() throws -> [Clip] {
    guard FileManager.default.fileExists(atPath: file.path) else { return [] }
    let attrs = try file.resourceValues(forKeys: [
      .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey,
    ])
    guard attrs.isRegularFile == true, attrs.isSymbolicLink == false, let n = attrs.fileSize,
      n <= 24 * 1024 * 1024
    else { throw Failure.malformed }
    let box = try AES.GCM.SealedBox(combined: Data(contentsOf: file))
    let bytes = try AES.GCM.open(box, using: key(false), authenticating: Self.context)
    let records = try PropertyListDecoder().decode([Record].self, from: bytes)
    let clips = records.map { $0.value.clip(date: $0.date, pin: .permanent) }
    guard clips.count <= 80, clips.reduce(0, { $0 + $1.size }) <= SessionVault.limit / 2 else {
      throw Failure.limit
    }
    return clips
  }
  func save(_ clips: [Clip]) throws {
    let manager = FileManager.default
    let permanent = clips.filter { $0.pinKind == .permanent }
    if permanent.isEmpty {
      do { try manager.removeItem(at: file) } catch let error as CocoaError
        where error.code == .fileNoSuchFile
      {}
      return
    }
    guard permanent.count <= 80, permanent.reduce(0, { $0 + $1.size }) <= SessionVault.limit / 2
    else { throw Failure.limit }
    let dir = file.deletingLastPathComponent()
    try manager.createDirectory(
      at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    let data = try encoder.encode(
      permanent.map { Record(value: SessionVault.Payload($0), date: $0.date) })
    let secret = try key(!manager.fileExists(atPath: file.path))
    guard
      let ciphertext = try AES.GCM.seal(data, using: secret, authenticating: Self.context).combined
    else { throw Failure.malformed }
    let tmp = dir.appendingPathComponent(UUID().uuidString)
    defer { try? manager.removeItem(at: tmp) }
    guard
      manager.createFile(atPath: tmp.path, contents: nil, attributes: [.posixPermissions: 0o600])
    else { throw Failure.malformed }
    let handle = try FileHandle(forWritingTo: tmp)
    try handle.write(contentsOf: ciphertext)
    try handle.synchronize()
    try handle.close()
    guard rename(tmp.path, file.path) == 0 else { throw Failure.malformed }
  }
}
