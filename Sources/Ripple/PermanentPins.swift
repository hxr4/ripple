import AppKit
import CryptoKit
import LocalAuthentication
import Security

enum PinKind { case none, temporary, permanent }

/// Only explicit permanent pins enter this store. The key is never in the file.
struct PermanentPins {
  enum Failure: Error { case keychain, malformed, limit, legacy, unavailable }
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

  static let header = Data("RPL2".utf8)
  // Domain separation keeps the comparison key independent of catalog encryption.
  func comparisonKey(create: Bool) throws -> SymmetricKey {
    HKDF<SHA256>.deriveKey(
      inputKeyMaterial: try key(create), info: Data("Ripple.pin.match.v1".utf8), outputByteCount: 32
    )
  }
  static func tag(_ id: String, using key: SymmetricKey) -> Data {
    Data(HMAC<SHA256>.authenticationCode(for: Data(id.utf8), using: key))
  }
  struct Slot: Codable {
    var match: Data?
    var image: Bool?
    var indexed: Bool { match?.count == 32 && image != nil }
    mutating func index(_ clip: Clip, using key: SymmetricKey) {
      let contentID =
        clip.data.map { "img" + Clip.digest($0) } ?? Clip.digest(Data(clip.title.utf8))
      match = PermanentPins.tag(contentID, using: key)
      image = clip.data != nil
      if alias == clip.title { alias = nil }
    }

    let number: Int
    let id: String
    let date: Date
    var alias: String?
    let size: Int
    let handle: Data
    let peer: Data
    let box: Data
    var placeholder: Clip {
      Clip(
        id: id, title: "Permanent pin \(number)", origin: "Touch ID", date: date,
        pinKind: .permanent, alias: alias, slot: number)
    }
    private static func derive(_ shared: SharedSecret, id: String) -> SymmetricKey {
      shared.hkdfDerivedSymmetricKey(
        using: SHA256.self, salt: Data(id.utf8), sharedInfo: Data("Ripple.slot.v2".utf8),
        outputByteCount: 32)
    }
    init(_ c: Clip, number: Int) throws {
      self.number = number
      id = UUID().uuidString
      date = c.date
      alias = c.alias
      size = c.size
      let ephemeral = P256.KeyAgreement.PrivateKey()
      peer = ephemeral.publicKey.x963Representation
      #if RIPPLE_TESTS
        let device = P256.KeyAgreement.PrivateKey()
        handle = device.rawRepresentation
      #else
        let auth = LAContext()
        defer { auth.invalidate() }
        guard SecureEnclave.isAvailable,
          auth.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil),
          let policy = SecAccessControlCreateWithFlags(
            nil, kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            [.privateKeyUsage, .biometryCurrentSet], nil)
        else { throw Failure.unavailable }
        let device = try SecureEnclave.P256.KeyAgreement.PrivateKey(
          accessControl: policy, authenticationContext: auth)
        handle = device.dataRepresentation
      #endif
      let key = Self.derive(
        try ephemeral.sharedSecretFromKeyAgreement(with: device.publicKey), id: id)
      let encoder = PropertyListEncoder()
      encoder.outputFormat = .binary
      guard
        let bytes = try AES.GCM.seal(
          encoder.encode(SessionVault.Payload(c)), using: key, authenticating: Data(id.utf8)
        ).combined
      else { throw Failure.malformed }
      box = bytes
    }
    func unlock(using context: LAContext) throws -> SessionVault.Payload {
      #if RIPPLE_TESTS
        let device = try P256.KeyAgreement.PrivateKey(rawRepresentation: handle)
      #else
        let device = try SecureEnclave.P256.KeyAgreement.PrivateKey(
          dataRepresentation: handle, authenticationContext: context)
      #endif
      let key = Self.derive(
        try device.sharedSecretFromKeyAgreement(
          with: P256.KeyAgreement.PublicKey(x963Representation: peer)), id: id)
      let bytes = try AES.GCM.open(
        AES.GCM.SealedBox(combined: box), using: key, authenticating: Data(id.utf8))
      return try PropertyListDecoder().decode(SessionVault.Payload.self, from: bytes)
    }
  }
  private func contents() throws -> Data {
    let attrs = try file.resourceValues(forKeys: [
      .isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey,
    ])
    guard attrs.isRegularFile == true, attrs.isSymbolicLink == false, let n = attrs.fileSize,
      n <= 24 * 1024 * 1024
    else { throw Failure.malformed }

    return try Data(contentsOf: file)
  }
  func read() throws -> [Slot] {
    guard FileManager.default.fileExists(atPath: file.path) else { return [] }
    let raw = try contents()
    guard raw.starts(with: Self.header) else { throw Failure.legacy }
    let bytes = try AES.GCM.open(
      AES.GCM.SealedBox(combined: raw.dropFirst(Self.header.count)), using: key(false),
      authenticating: Self.header)
    let slots = try PropertyListDecoder().decode([Slot].self, from: bytes)
    guard slots.count <= 80, Set(slots.map(\.number)).count == slots.count,
      Set(slots.map(\.id)).count == slots.count,
      slots.allSatisfy({
        (1...80).contains($0.number) && (0...SessionVault.limit / 2).contains($0.size)
      }),
      slots.reduce(0, { $0 + $1.size }) <= SessionVault.limit / 2
    else { throw Failure.limit }
    return slots.sorted { $0.number < $1.number }
  }
  // Called only after explicit Touch ID approval. Never stage legacy data in the picker.
  func migrate(using auth: LAContext, stillAllowed: () -> Bool) throws {
    let raw = try contents()
    let indexKey = try comparisonKey(create: false)
    var next: [Slot]
    if raw.starts(with: Self.header) {
      next = try read()
    } else {
      let data = try AES.GCM.open(
        AES.GCM.SealedBox(combined: raw), using: key(false), authenticating: Self.context)
      let records = try PropertyListDecoder().decode([Record].self, from: data)
      guard records.count <= 80 else { throw Failure.limit }
      next = try records.enumerated().map {
        try Slot(
          $0.element.value.clip(date: $0.element.date, pin: .permanent), number: $0.offset + 1)
      }
    }
    // Verify the actual device handles before replacing the old catalog.
    for i in next.indices where !next[i].indexed {
      guard stillAllowed() else { throw Failure.unavailable }
      let payload = try next[i].unlock(using: auth)
      next[i].index(payload.clip(date: next[i].date, pin: .permanent), using: indexKey)
    }
    guard stillAllowed(), try contents() == raw else { throw Failure.unavailable }
    try save(next)
  }
  func save(_ permanent: [Slot]) throws {
    let manager = FileManager.default
    if permanent.isEmpty {
      // Never recursively remove a directory at the expected file path.
      if unlink(file.path) != 0 && errno != ENOENT { throw Failure.unavailable }
      return
    }
    guard permanent.count <= 80, permanent.reduce(0, { $0 + $1.size }) <= SessionVault.limit / 2
    else { throw Failure.limit }
    let dir = file.deletingLastPathComponent()
    try manager.createDirectory(
      at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])

    let attrs = try dir.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey])
    guard attrs.isDirectory == true, attrs.isSymbolicLink == false else { throw Failure.malformed }
    try manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: dir.path)
    var folder = dir
    var settings = URLResourceValues()
    settings.isExcludedFromBackup = true
    try folder.setResourceValues(settings)
    let encoder = PropertyListEncoder()
    encoder.outputFormat = .binary
    let data = try encoder.encode(permanent)
    let secret = try key(!manager.fileExists(atPath: file.path))
    guard let sealed = try AES.GCM.seal(data, using: secret, authenticating: Self.header).combined
    else { throw Failure.malformed }
    let ciphertext = Self.header + sealed
    guard ciphertext.count <= 24 * 1024 * 1024 else { throw Failure.limit }
    let tmp = dir.appendingPathComponent(UUID().uuidString)
    defer { try? manager.removeItem(at: tmp) }
    let fd = Darwin.open(tmp.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
    guard fd >= 0 else { throw Failure.unavailable }
    let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
    try handle.write(contentsOf: ciphertext)
    try handle.synchronize()
    try handle.close()
    guard rename(tmp.path, file.path) == 0 else { throw Failure.malformed }
  }
}
