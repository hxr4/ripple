import AppKit
import CryptoKit
import LocalAuthentication

let scratch = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
defer { try? FileManager.default.removeItem(at: scratch) }
let testKey = SymmetricKey(size: .bits256)
let store = PermanentPins(file: scratch.appendingPathComponent("pins.bin"), key: { _ in testKey })

let pb = NSPasteboard.withUniqueName()
defer { pb.releaseGlobally() }
let suiteName = "RippleTests." + UUID().uuidString
let prefs = UserDefaults(suiteName: suiteName)!
defer { prefs.removePersistentDomain(forName: suiteName) }
let h = History(preferences: prefs, board: pb, persistence: store)
h.beginViewing()
func put(_ s: String) {
  pb.clearContents()
  pb.setString(s, forType: .string)
  h.capture(pb, manual: true)
}
put("hello 👋")
put("second")
put("hello 👋")
precondition(h.items.count == 2 && h.current!.title == "hello 👋")
h.pin(h.current!)
for i in 0..<90 { put(String(i)) }
precondition(h.items.count == 80 && h.items.last!.pinned)
h.switchTo(.pins)
precondition(h.write(h.current!, to: pb) && pb.string(forType: .string) == "hello 👋")
pb.clearContents()
pb.setString("secret", forType: .string)
pb.setString("x", forType: .init("org.nspasteboard.ConcealedType"))
h.capture(pb, manual: true)
precondition(!h.items.contains { $0.title == "secret" })
let bitmap = NSBitmapImageRep(
  bitmapDataPlanes: nil, pixelsWide: 100, pixelsHigh: 50, bitsPerSample: 8, samplesPerPixel: 4,
  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
for (f, t) in [(NSBitmapImageRep.FileType.png, NSPasteboard.PasteboardType.png), (.tiff, .tiff)] {
  let d = bitmap.representation(using: f, properties: [:])!
  pb.clearContents()
  pb.setData(d, forType: t)
  h.capture(pb, manual: true)
  h.switchTo(.images)
  precondition(h.current?.preview != nil && h.write(h.current!, to: pb) && pb.data(forType: t) == d)
}
h.query = "100 × 50"
precondition(h.rows.count == 2)
h.query = ""
let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".png")
defer { try? FileManager.default.removeItem(at: file) }
try bitmap.representation(using: .png, properties: [:])!.write(to: file)
precondition(
  h.write(
    Clip(id: "test", title: "Screenshot", origin: "Screenshot", type: .png, file: file), to: pb))
precondition(pb.data(forType: .png) != nil)
print(
  "Passed text, Unicode, deduplication, pins, retention, concealed data, PNG, TIFF, search and screenshot round trips"
)
h.switchTo(.history)
let html = Data("<b>Ripple HTML</b>".utf8)
pb.clearContents()
pb.setString("Ripple HTML", forType: .string)
pb.setData(html, forType: .html)
h.capture(pb, manual: true)
precondition(h.current!.rich == nil)
h.capture(pb, manual: true, formatted: true)
let formatted = h.current!
precondition(h.write(formatted, to: pb) && pb.data(forType: .html) == html)
precondition(
  h.write(formatted, plain: true, to: pb) && pb.data(forType: .html) == nil
    && pb.string(forType: .string) == "Ripple HTML")
put("git status --short")
put("let name = 123")
h.switchTo(.code)
h.query = "short git"
precondition(h.rows.count == 1)
h.query = ""
h.switchTo(.history)
let sample = NSBitmapImageRep(
  bitmapDataPlanes: nil, pixelsWide: 900, pixelsHigh: 180, bitsPerSample: 8, samplesPerPixel: 4,
  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: sample)!
NSColor.white.setFill()
NSRect(x: 0, y: 0, width: 900, height: 180).fill()
("RIPPLE TEST" as NSString).draw(
  at: NSPoint(x: 80, y: 45),
  withAttributes: [
    .font: NSFont.systemFont(ofSize: 76, weight: .bold), .foregroundColor: NSColor.black,
  ])
NSGraphicsContext.current = nil
pb.clearContents()
pb.setData(sample.representation(using: .png, properties: [:])!, forType: .png)
precondition(h.capture(pb, manual: true))
let testClip = h.current!
var result = ""
h.recognize(testClip) { result = $0.title }
let end = Date().addingTimeInterval(20)
while h.recognizing && Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
precondition(result.contains("RIPPLE TEST"))
print("Passed rich and plain text, code recognition, multiword filter and on-device OCR")

let board = NSPasteboard.withUniqueName()
defer { board.releaseGlobally() }
func stage(_ text: String) {
  board.clearContents()
  board.setString(text, forType: .string)
}
stage("before first launch")
let privacy = History(preferences: prefs, board: board, persistence: store)
privacy.beginViewing()
precondition(privacy.automatic && !privacy.paused)
precondition(!privacy.capture(board))
privacy.setCapture(automatic: true, paused: false, board: board)
precondition(!privacy.capture(board))
stage("ordinary note")
precondition(privacy.capture(board))
privacy.pin(privacy.current!)
let original = privacy.items.map(\.id)
let synthetic = String(repeating: "x", count: 22)
let blocked = [
  "password", "P@ssw0rd!", "correctHorse42", "493 802", "１２３４５６",
  "user: name\npassword: ordinary words", "mysql://user:example@localhost/demo",
  "export OPENAI_API_KEY='example'", "apiKey = 'sample'", "Authorization: Bearer test",
  "Access_token: demo", "Cookie: session=example", "the verification code is 123456",
  "http://example.test/?token=short", "-----BEGIN OPENSSH PRIVATE KEY-----",
  "sk-" + synthetic, "ghp_" + synthetic, "github_pat_" + synthetic, "AIza" + synthetic,
  "AKIA" + synthetic, "xoxb-" + synthetic, "glpat-" + synthetic,
  "sk_live_" + synthetic, "hf_" + synthetic, "eyJaaaaa.aaaaa.bbbbb",
  "pass\u{200B}word = simple", "4242 4242 4242 4242",
  String(repeating: "z", count: 65537),
]
for (index, candidate) in blocked.enumerated() {
  stage(candidate)
  precondition(!privacy.capture(board), "auto rejected fixture \(index)")
  precondition(!privacy.capture(board, manual: true), "manual rejected fixture \(index)")
  precondition(privacy.items.map(\.id) == original)
}
for marker in [
  "org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType",
  "org.nspasteboard.AutoGeneratedType", "com.agilebits.onepassword",
] {
  stage("visible title")
  board.setString("marker", forType: .init(marker))
  precondition(!privacy.capture(board, manual: true))
}
stage("visible title")
board.setString("com.apple.Passwords", forType: Privacy.sourceType)
precondition(!privacy.capture(board, manual: true))
precondition(Privacy.blockedSource("com.bitwarden.desktop"))
let one = NSPasteboardItem()
one.setString("first", forType: .string)
let two = NSPasteboardItem()
two.setString("second", forType: .string)
two.setString("x", forType: .init("org.nspasteboard.ConcealedType"))
board.clearContents()
board.writeObjects([one, two])
precondition(!privacy.capture(board, manual: true))
stage("harmless title")
board.setString("<div data-password='fixture'>harmless title</div>", forType: .html)
precondition(privacy.capture(board) && privacy.current?.rich == nil)
precondition(!privacy.capture(board, manual: true, formatted: true))
board.clearContents()
board.setData(testClip.data!, forType: .png)
precondition(!privacy.capture(board))
board.setString("password=hidden", forType: .string)
precondition(!privacy.capture(board, manual: true))
privacy.setCapture(automatic: true, paused: true, board: board)
stage("during pause")
precondition(!privacy.capture(board, manual: true))
privacy.setCapture(automatic: true, paused: false, board: board)
precondition(!privacy.capture(board))
privacy.expire(now: Date().addingTimeInterval(3601))
precondition(privacy.items.count == 1 && privacy.items[0].pinned)
privacy.remove()
precondition(privacy.items.isEmpty)
precondition(privacy.write(Clip(id: "ocr", title: "Image output", origin: "Image text"), to: board))
precondition(!privacy.capture(board) && privacy.items.isEmpty)
precondition(
  privacy.write(
    Clip(id: "file", title: "Screenshot", origin: "Screenshot", type: .png, file: file), to: board))
precondition(!privacy.capture(board) && privacy.items.isEmpty)
stage("previous content")
privacy.query = "query"
privacy.clear(board)
precondition(privacy.query.isEmpty && !privacy.capture(board))
precondition(board.string(forType: .string) == "previous content")
for safe in [
  "Schedule our design review", "git status --short", "https://example.org/docs",
  "let result = clips.filter { $0.pinned }", "hello 👋",
] {
  stage(safe)
  precondition(privacy.capture(board))
}
print(
  "Privacy checks passed for \(blocked.count) synthetic fixtures, source and type markers, multi-item boards, rich data, images, pause, expiry, clear and output isolation"
)

for link in ["https://example.org/?key=abc", "https://example.org/callback?code=test"] {
  precondition(Privacy.sensitive(link))
}
let countBeforeRemoval = privacy.items.count
privacy.remove()
precondition(privacy.items.count == countBeforeRemoval - 1)
privacy.setCapture(automatic: false, paused: false, board: board)
stage("new manual note")
precondition(!privacy.capture(board))
precondition(privacy.capture(board, manual: true))
privacy.pin(privacy.current!)
let capturedAt = privacy.current!.date
precondition(privacy.write(privacy.current!, to: board))
privacy.expire(now: capturedAt.addingTimeInterval(3600))
precondition(privacy.items.count == 1 && privacy.items[0].pinned)
privacy.remove()
print("Passed URL credentials, individual removal, manual save and temporary pin retention")

let auto = History(
  preferences: UserDefaults(suiteName: suiteName)!, board: board, persistence: store)
precondition(!auto.automatic && auto.storedCount == 0)
auto.setCapture(automatic: true, paused: false, board: board)
let restarted = History(
  preferences: UserDefaults(suiteName: suiteName)!, board: board, persistence: store)
precondition(restarted.automatic && !restarted.capture(board))
stage("capture without opening picker")
precondition(restarted.capture(board) && restarted.items.isEmpty && restarted.storedCount == 1)
restarted.beginViewing()
precondition(restarted.current?.title == "capture without opening picker")
restarted.pin(restarted.current!)
restarted.endViewing()
precondition(restarted.items.isEmpty && restarted.storedCount == 1)
stage("a second note")
precondition(restarted.capture(board))
restarted.beginViewing()
precondition(restarted.items.count == 2 && restarted.items.last!.pinned)
restarted.suspend("display", board: board)
restarted.suspend("system", board: board)
stage("during sleep")
restarted.resume("system", board: board)
precondition(restarted.automatic && restarted.suspended && !restarted.capture(board))
restarted.resume("display", board: board)
precondition(!restarted.suspended && restarted.storedCount == 1 && !restarted.capture(board))
stage("normal after wake")
precondition(restarted.capture(board))
restarted.beginViewing()
precondition(restarted.current?.title == "normal after wake")
restarted.endViewing()
let beforeSecret = board.changeCount
stage("password=ordinary")
let afterCopy = board.changeCount
precondition(!restarted.capture(board))
precondition(
  board.changeCount == afterCopy && afterCopy != beforeSecret
    && board.string(forType: .string) == "password=ordinary")
restarted.expire(now: Date().addingTimeInterval(3601))
precondition(restarted.storedCount == 1)
restarted.setCapture(automatic: true, paused: true, board: board)
let pausedAgain = History(
  preferences: UserDefaults(suiteName: suiteName)!, board: board, persistence: store)
stage("private pause")
precondition(pausedAgain.paused && !pausedAgain.capture(board))
pausedAgain.setCapture(automatic: false, paused: false, board: board)
pausedAgain.suspend("session", board: board)
pausedAgain.resume("session", board: board)
precondition(!pausedAgain.automatic)
let preferenceKeys = Set(prefs.persistentDomain(forName: suiteName)!.keys)
precondition(preferenceKeys == ["filteredAutomaticText", "capturePaused"])
print(
  "Defaults, relaunch, overlapping sleep events, pause, closed storage, expiry and unmodified secret clipboard passed"
)
h.endViewing()
h.beginViewing()
precondition(h.items.contains { $0.preview != nil && $0.data == testClip.data })
h.clear(pb)
h.endViewing()
h.beginViewing()
precondition(h.storedCount == 0 && h.items.isEmpty)
print("Sealed image round trip and clearing passed")
for sampleText in ["dev2@example.org", "v3.2.0", "report-2026.pdf", "Ripple-3.2-arm64.pkg"] {
  precondition(!Privacy.sensitive(sampleText))
}
let richHistory = History(preferences: prefs, board: board, persistence: store)
stage("styled note")
board.setData(html, forType: .html)
precondition(richHistory.capture(board, manual: true, formatted: true))
richHistory.beginViewing()
precondition(richHistory.current?.rich == html && richHistory.current?.richType == .html)
richHistory.remove()
richHistory.endViewing()
richHistory.beginViewing()
precondition(richHistory.items.isEmpty && richHistory.storedCount == 0)
print("Common filenames, versions, email, rich clip recovery and removal passed")

func fresh() -> History {
  let h = History(preferences: prefs, board: board, persistence: store)
  h.beginViewing()
  return h
}
let pins = fresh()
pins.setCapture(automatic: true, paused: false, board: board)
let now = ContinuousClock.now
stage("password=synthetic")
precondition(pins.privacyOn && !pins.capture(board))
pins.setPrivacy(false, board: board, now: now)
precondition(!pins.capture(board))
stage("password=synthetic")
precondition(pins.capture(board))
pins.checkPrivacy(now: now.advanced(by: .seconds(899)), board: board)
precondition(!pins.privacyOn)
pins.checkPrivacy(now: now.advanced(by: .seconds(900)), board: board)
stage("password=second")
precondition(pins.privacyOn && !pins.capture(board))
pins.setPrivacy(false, board: board)
stage("password=explicitly-concealed")
board.setString("1", forType: .init("org.nspasteboard.ConcealedType"))
precondition(!pins.capture(board))
stage("temporary fixture")
precondition(pins.capture(board))
pins.setPin(pins.current!, .temporary)
precondition(!FileManager.default.fileExists(atPath: store.file.path))
stage("permanent fixture")
precondition(pins.capture(board))
pins.setPin(pins.current!, .permanent)
pins.switchTo(.pins)
precondition(pins.current?.pinKind == .permanent)
let bytes = try Data(contentsOf: store.file)
precondition(bytes.range(of: Data("permanent fixture".utf8)) == nil)
let restored = try store.read().slots
let clear = try restored[0].unlock(using: LAContext())
precondition(clear.title == "permanent fixture" && pins.current?.title == "Permanent pin 1")
precondition(!pins.write(pins.current!, to: board))
pins.query = "fixture"
precondition(pins.rows.count == 1 && pins.rows.first?.pinKind == .temporary)
pins.query = ""
pins.beginRename(pins.current!)
pins.draft = "Lab machine"
pins.finishRename()
let named = try Data(contentsOf: store.file)
precondition(named.range(of: Data("Lab machine".utf8)) == nil)
let attrs = try FileManager.default.attributesOfItem(atPath: store.file.path)
precondition(attrs[.posixPermissions] as? Int == 0o600)

pins.suspend("display", board: board)
pins.resume("display", board: board)
pins.beginViewing()
pins.expire(now: Date().addingTimeInterval(86400))
precondition(pins.privacyOn && pins.items.count == 2 && pins.items.allSatisfy(\.pinned))
let afterRestart = fresh()
precondition(afterRestart.items.count == 1 && afterRestart.current?.pinKind == .permanent)
afterRestart.setPin(afterRestart.current!, .temporary)
precondition(fresh().current?.label == "Lab machine" && afterRestart.current?.pinKind == .permanent)
afterRestart.setPin(afterRestart.current!, .none)
precondition(afterRestart.current?.slot == 1)
afterRestart.remove()
precondition(fresh().items.isEmpty)
board.clearContents()
board.setData(testClip.data!, forType: .png)
precondition(afterRestart.capture(board, manual: true))
afterRestart.setPin(afterRestart.current!, .permanent)
let lockedImage = try fresh().slots[0].unlock(using: LAContext())
precondition(lockedImage.data == testClip.data && fresh().current?.data == nil)
let bad = PermanentPins(file: store.file, key: { _ in throw PermanentPins.Failure.keychain })
let locked = History(preferences: prefs, board: board, persistence: bad)
locked.beginViewing()
precondition(locked.items.isEmpty && !locked.message.isEmpty)
let imageBytes = try Data(contentsOf: store.file)
stage("unrelated item")
precondition(!locked.capture(board))
let preserved = try Data(contentsOf: store.file)
precondition(preserved == imageBytes && locked.items.isEmpty)
try Data("invalid file".utf8).write(to: store.file)
let unavailable = fresh()
precondition(unavailable.items.isEmpty && !unavailable.message.isEmpty)
precondition(afterRestart.clear(board) && fresh().items.isEmpty)
print(
  "Privacy on/off, timeout, sleep, both pin types, restore, image, conversion, unpin, removal, clear and key/file failure checks passed"
)
let shot = Clip(id: file.path, title: "Screenshot", origin: "Screenshot", type: .png, file: file)
afterRestart.setPin(shot, .permanent)
let photo = try fresh().slots[0].unlock(using: LAContext())
precondition(photo.data != nil && fresh().current?.preview == nil)
precondition(afterRestart.clear(board))
print("Protected image, non-disclosure and alias checks passed")
let newHistory = fresh()
stage("swift deployment")
precondition(newHistory.capture(board))
newHistory.beginRename(newHistory.current!)
newHistory.draft = "Staging server"
newHistory.finishRename()
newHistory.query = "stg svr"
precondition(newHistory.current?.title == "swift deployment")
newHistory.query = ""
newHistory.retention = 15
precondition(fresh().retention == 15)
newHistory.expire(now: Date().addingTimeInterval(910))
precondition(newHistory.items.isEmpty)
for i in 1...10 {
  stage("test node \(i)")
  precondition(newHistory.capture(board))
  newHistory.setPin(newHistory.current!, .permanent)
}
precondition(newHistory.slots.map(\.number) == Array(1...10))
newHistory.remove(newHistory.items[0])
precondition(fresh().slots.first?.number == 2)
stage("replacement node")
precondition(newHistory.capture(board))
newHistory.setPin(newHistory.current!, .permanent)
let stable = try fresh().slots[1].unlock(using: LAContext())
precondition(stable.title == "test node 2")
var damaged = try Data(contentsOf: store.file)
damaged[damaged.count - 1] ^= 1
try damaged.write(to: store.file)
precondition(fresh().items.isEmpty)
precondition(newHistory.clear(board))
struct Old: Codable {
  let value: SessionVault.Payload
  let date: Date
}
let old = Old(
  value: SessionVault.Payload(Clip(id: "legacy", title: "migration fixture", origin: "Test")),
  date: Date())
let oldBytes = try AES.GCM.seal(
  PropertyListEncoder().encode([old]), using: testKey,
  authenticating: Data("Ripple.permanent-pins.v1".utf8)
).combined!
try oldBytes.write(to: store.file)
let upgrade = fresh()
precondition(upgrade.legacy && upgrade.items.isEmpty)
try upgrade.upgrade(using: LAContext(), board: board, allowed: { true })
let migrated = try fresh().slots[0].unlock(using: LAContext())
precondition(migrated.title == "migration fixture" && fresh().current?.title == "Permanent pin 1")
precondition(DeveloperTool.compact.transform("{ \"ok\": true }") == "{\"ok\":true}")
precondition(DeveloperTool.pretty.transform("invalid") == nil)
precondition(DeveloperTool.decode.transform(DeveloperTool.encode.transform("🧪")!) == "🧪")
precondition(DeveloperTool.url.transform("a b/") == "a%20b%2F")
print(
  "Stable slots, tamper rejection, migration, rename, fuzzy search, retention and transforms passed"
)

var full = SessionVault()
let occupied = fresh().slots
try full.reserve(occupied)
for n in 1...79 {
  precondition(
    full.add(Clip(id: "item-\(n)", title: "item \(n)", origin: "Test", pinKind: .temporary)))
}
precondition(!full.add(Clip(id: "overflow", title: "overflow", origin: "Test")))
precondition(full.count + occupied.count == 80)
var sized = SessionVault()
try sized.reserve(occupied)
let oversizedPin = Clip(
  id: "too-large", title: "image", origin: "Test", data: Data(count: SessionVault.limit / 2),
  type: .png, pinKind: .temporary)
precondition(!sized.add(oversizedPin))
precondition(ClipSearch.score("abc", "abc")! < ClipSearch.score("abc", "a b c")!)
precondition(ClipSearch.score("abc", "cba") == nil)
precondition(DeveloperTool.decode.transform("!!!!") == nil)
precondition(DeveloperTool.unurl.transform("a%2Fb") == "a/b")
print("Combined pin count and payload ceilings, search rank and invalid input passed")
precondition(
  DeliveryFocus.decision(originalApp: false, originalField: true, elapsed: .milliseconds(450))
    == .wait)
precondition(
  DeliveryFocus.decision(originalApp: true, originalField: nil, elapsed: .milliseconds(500))
    == .wait)
precondition(
  DeliveryFocus.decision(originalApp: true, originalField: false, elapsed: .milliseconds(600))
    == .cancel)
precondition(
  DeliveryFocus.decision(originalApp: true, originalField: true, elapsed: .milliseconds(700))
    == .ready)
precondition(
  DeliveryFocus.decision(originalApp: false, originalField: true, elapsed: .seconds(2)) == .cancel)
print("Delayed focus restoration, field change and timeout checks passed")

// Regression cases from the build 9 audit. Only private pasteboards and generated fixtures.
let release = fresh()
precondition(release.clear(board))
release.setCapture(automatic: true, paused: false, board: board)
for fixture in [
  "sshpass -p 'demo123!' ssh example.invalid", "X-Auth: sample-secret-value", "Your code is 123456",
  "123456 is your code", "--password demo123", "mysql -pdummy",
] {
  stage(fixture)
  let n = board.changeCount
  precondition(
    !release.capture(board) && !release.capture(board, manual: true),
    "Sensitive context admitted: \(fixture)")
  precondition(board.changeCount == n && board.string(forType: .string) == fixture)
}
for fixture in [
  "dev1.example.test", "123e4567-e89b-12d3-a456-426614174000", "git status --short", "{\"a\":true}",
  "hello%20world", "ssh user@example.invalid", "four ordinary words here",
] {
  stage(fixture)
  precondition(release.capture(board), "False positive: \(fixture)")
}
release.toggleExcluded("Local.Test.Editor", board: board)
stage("excluded")
board.setString("local.test.editor", forType: Privacy.sourceType)
precondition(!release.capture(board) && !release.capture(board, manual: true))
precondition(fresh().excluded("LOCAL.TEST.EDITOR"))
release.toggleExcluded("local.test.editor", board: board)
stage("allowed")
board.setString("local.test.editor", forType: Privacy.sourceType)
precondition(release.capture(board))
release.setShield(true, board: board)
stage("during sharing")
precondition(!release.capture(board) && !release.capture(board, manual: true))
release.setShield(false, board: board)
release.beginViewing()
precondition(!release.capture(board))
stage("after sharing")
precondition(release.capture(board))
let normalInputs: [DeveloperTool: String] = [
  .pretty: "{\"a\":true}", .compact: "{ \"a\": true }", .upper: "test value", .lower: "TEST VALUE",
  .strip: " test value ", .url: "hello world", .unurl: "hello%20world", .encode: "Hello world",
  .decode: "SGVsbG8gd29ybGQ=",
]
for tool in DeveloperTool.allCases {
  let input = normalInputs[tool]!
  if tool == .decode { release.setPrivacy(false, board: board) }
  stage(input)
  precondition(release.capture(board))
  release.setPrivacy(true, board: board)
  let result = release.toolOutput(tool, for: release.current!)
  precondition(result?.title == tool.transform(input), "Tool failed: \(tool)")
  precondition(release.write(result!, to: board) && !release.capture(board))
}
release.setPrivacy(false, board: board)
stage(Data("password=fixture".utf8).base64EncodedString())
precondition(release.capture(board))
release.setPrivacy(true, board: board)
precondition(release.toolOutput(.decode, for: release.current!) == nil)
print(
  "Context filters, clipboard preservation, normal copies, exclusions, shield and all nine tool actions passed"
)
precondition(release.clear(board))
let phrase = "copper river empty garden"
stage("unchanged system copy")
let n = board.changeCount
try release.createSecret(phrase, name: "Lab account")
precondition(board.changeCount == n && release.items.count == 1 && release.current!.slot == 1)
let relaunched = fresh()
for enabled in [true, false] {
  relaunched.setPrivacy(enabled, board: board)
  stage(phrase)
  precondition(!relaunched.capture(board) && !relaunched.capture(board, manual: true))
  precondition(board.string(forType: .string) == phrase)
}
relaunched.query = "copper"
precondition(relaunched.rows.isEmpty)
relaunched.query = ""
relaunched.pending = .init(id: relaunched.current!.id, deleting: true)
precondition(fresh().slots.count == 1)
relaunched.pending = nil
precondition(fresh().slots.count == 1)
relaunched.pending = .init(id: relaunched.current!.id, deleting: true)
relaunched.confirmAction()
precondition(fresh().slots.isEmpty)
stage(phrase)
precondition(relaunched.capture(board))
relaunched.pending = .init(id: relaunched.current!.id, deleting: false)
relaunched.confirmAction()
let repeatHistory = fresh()
stage(phrase)
precondition(!repeatHistory.capture(board))
precondition(repeatHistory.clear(board))
let preIndex = try PermanentPins.Slot(Clip(id: "pre", title: phrase, origin: "Old"), number: 4)
func writeOldCatalog(_ slots: [PermanentPins.Slot]) throws {
  let header = PermanentPins.previousHeader
  let old = try AES.GCM.seal(PropertyListEncoder().encode(slots), using: testKey,
    authenticating: header).combined!
  try (header + old).write(to: store.file)
}
try writeOldCatalog([preIndex])
let upgradePreview = fresh()
stage(phrase)
precondition(upgradePreview.legacy && !upgradePreview.capture(board))
let oldFile = try Data(contentsOf: store.file)
do {
  try upgradePreview.upgrade(using: LAContext(), board: board, allowed: { false })
  fatalError()
} catch PermanentPins.Failure.unavailable {}
let stillOld = try Data(contentsOf: store.file)
precondition(oldFile == stillOld)
try upgradePreview.upgrade(using: LAContext(), board: board, allowed: { true })
let protectedAgain = fresh()
stage(phrase)
precondition(protectedAgain.slots.first?.number == 4 && !protectedAgain.capture(board))
stage("ordinary text after upgrade")
precondition(protectedAgain.capture(board))
precondition(protectedAgain.clear(board))
print(
  "Direct pin entry, repeated copies, delete confirmation, canceled migration and build 9 upgrade passed"
)

// Build 11. Simulate elapsed time without touching real biometrics or the system clipboard.
let timed = fresh()
precondition(timed.privacyMinutes == 15 && timed.pinMinutes == -1 && timed.authorization() == nil)
let anchor = ContinuousClock.now
precondition(History.durations == [5, 15, 30, 60])
prefs.set(0, forKey: "privacyMinutes")
let previouslyUnlimited = fresh()
precondition(previouslyUnlimited.privacyMinutes == 15 && prefs.integer(forKey: "privacyMinutes") == 15)
previouslyUnlimited.setPrivacy(false, board: board, now: anchor)
previouslyUnlimited.checkPrivacy(now: anchor.advanced(by: .seconds(900)), board: board)
precondition(previouslyUnlimited.privacyOn)
for duration in History.durations {
  timed.setPrivacyMinutes(duration, board: board)
  timed.setPrivacy(false, board: board, now: anchor)
  timed.checkPrivacy(
    now: anchor.advanced(by: .seconds(duration * 60 - 1)), board: board)
  precondition(!timed.privacyOn)
  timed.checkPrivacy(now: anchor.advanced(by: .seconds(duration * 60)), board: board)
  precondition(timed.privacyOn)
  stage("password=synthetic fixture")
  precondition(!timed.capture(board))
  let relaunched = fresh()
  precondition(relaunched.privacyOn && relaunched.privacyMinutes == duration)
}
timed.suspend("lock", board: board)
precondition(timed.privacyOn)
timed.resume("lock", board: board)
timed.setPrivacyMinutes(123, board: board)
timed.setPrivacyMinutes(0, board: board)
precondition(timed.privacyMinutes == 60)
for duration in History.pinDurations {
  timed.setPinMinutes(duration)
  let context = LAContext()
  timed.rememberAuthorization(context, now: anchor)
  if duration == -1 {
    precondition(timed.authorization() == nil)
    continue
  }
  precondition(
    timed.authorization(
      now: anchor.advanced(by: .seconds(duration == 0 ? 100000 : duration * 60 - 1))) === context)
  precondition(context.interactionNotAllowed)
  if duration > 0 {
    precondition(timed.authorization(now: anchor.advanced(by: .seconds(duration * 60))) == nil)
  }
  let relaunched = fresh()
  precondition(
    relaunched.pinMinutes == duration && !relaunched.pinsUnlocked
      && relaunched.authorization() == nil)
}
timed.lockPins()
precondition(!timed.pinsUnlocked)
for reason in ["system", "display", "session", "lock"] {
  timed.rememberAuthorization(LAContext())
  precondition(timed.pinsUnlocked)
  timed.suspend(reason, board: board)
  timed.resume(reason, board: board)
  precondition(timed.authorization() == nil)
}
timed.rememberAuthorization(LAContext())
timed.setShield(true, board: board)
timed.setShield(false, board: board)
precondition(!timed.pinsUnlocked)
timed.rememberAuthorization(LAContext())
timed.setCapture(automatic: true, paused: true, board: board)
timed.setCapture(automatic: true, paused: false, board: board)
precondition(!timed.pinsUnlocked)
timed.rememberAuthorization(LAContext())
timed.setPinMinutes(5)
precondition(!timed.pinsUnlocked)
timed.rememberAuthorization(LAContext())
precondition(timed.clear(board) && !timed.pinsUnlocked)
print(
  "Privacy restoration choices, session deadlines, relaunch, lock, sleep, pause, shield and clear passed"
)

for (i, text) in [
  "spin up the server", "kubectl get secret my-app", "refactor the token parser",
  "/Users/test/Projects/ripple-34/Sources/History.swift", "./my-release-v2/bin/ripple",
  "https://example.invalid/tutorials/getting-started-with-ripple?lang=en",
  "abcdef0123456789abcdef0123456789abcdef01", "updateClipboardHistoryAfterApplicationLaunch",
  "func updateClipboardHistoryAfterApplicationLaunch()", "pinboard: available", "spin: demo", "https://example.org/task-listing-page",
  "/Users/demo/Development/Example2", "fetchHTTPResponseFromLocalStorage",
].enumerated() { precondition(!Privacy.sensitive(text), "Safe filter case \(i)") }
for (i, text) in [
  "DB_PASSWORD=fixture", "PIN: 0000", "key = fake", "Bearer demo", "qXpZkLtMfBtR", "fake/word1!",
  "//user:fixture@example.invalid", "https://example.invalid/ghp_" + synthetic, "https://demo:fake@example.invalid",
  "https://example.invalid/?DB_PASSWORD=fake", "https://example.invalid/?%74oken=fake",
  "/tmp/API_KEY=fake", "-----BEGIN PRIVATE KEY-----", "eyJdemoA.fakeData.fakeOnly",
  "ghp_" + synthetic, "qXvKzMwJrTsGbNtV", "Xx8!fixtureOnly", "key: " + String(repeating:"a",count:40),
].enumerated() { precondition(Privacy.sensitive(text), "Sensitive filter case \(i)") }
print("Filter boundary, URL, path, identifier and synthetic secret checks passed")

// Fully indexed build 11 must migrate too, including short values.
let fakeShort = Clip(id: "fake", title: "0071", origin: "Test", alias: "Lab")
var priorSlot = try PermanentPins.Slot(fakeShort, number: 7)
priorSlot.index(fakeShort, using: SymmetricKey(size: .bits256))
precondition(priorSlot.indexed)
try writeOldCatalog([priorSlot])
let waiting = fresh()
let beforeUpgrade = try Data(contentsOf: store.file)
stage("safe sample")
precondition(waiting.legacy && !waiting.capture(board))
var checks = 0
do {
  try waiting.upgrade(using: LAContext(), board: board) { checks += 1; return checks < 4 }
  fatalError("Canceled conversion replaced a pin")
} catch PermanentPins.Failure.unavailable {}
let afterCancel = try Data(contentsOf: store.file)
precondition(beforeUpgrade == afterCancel)
try waiting.upgrade(using: LAContext(), board: board) { true }
let updated = try store.read()
let slot7 = updated.slots[0]
let unlocked7 = try slot7.unlock(using: LAContext())
precondition(slot7.indexed && slot7.number == 7 && slot7.alias == "Lab")
precondition(slot7.match != priorSlot.match && unlocked7.title == fakeShort.title)
let reopened = fresh()
reopened.setPrivacy(false, board: board)
stage(fakeShort.title)
precondition(!reopened.capture(board) && !reopened.capture(board, manual: true))
stage("0072")
precondition(reopened.capture(board))
precondition(reopened.clear(board))
print("Device index, canceled conversion, existing indexed slots and short repeat copies passed")

for reason in ["lock", "system", "display", "session"] {
  let retention = fresh()
  retention.retention = 0
  stage("pinned sample")
  precondition(retention.capture(board))
  retention.pin(retention.current!)
  stage("unpinned sample")
  precondition(retention.capture(board))
  retention.suspend(reason, board: board)
  retention.resume(reason, board: board)
  retention.beginViewing()
  precondition(retention.items.count == 1 && retention.current?.pinKind == .temporary)
}
print("Lock, system sleep, display sleep and session clearing passed")

let oversized = fresh()
let boundary = String(repeating: "sample. ", count: 8192)
precondition(boundary.utf8.count == 65536)
stage(boundary)
precondition(oversized.capture(board))
let initialCount = oversized.storedCount
oversized.endViewing()
stage(boundary + "a")
let oversizedCount = board.changeCount
precondition(!oversized.capture(board))
oversized.switchTo(.history)
precondition(!oversized.capture(board))
oversized.beginViewing()
precondition(oversized.message == History.tooLarge && oversized.storedCount == initialCount)
precondition(!oversized.capture(board, manual: true) && oversized.message == History.tooLarge)
precondition(oversizedCount == board.changeCount)
stage(String(repeating: "🌊", count: 16385))
precondition(!oversized.capture(board) && oversized.message == History.tooLarge)
stage("short plain text")
board.setData(Data(repeating: 65, count: 65537), forType: .html)
precondition(!oversized.capture(board, manual: true, formatted: true))
precondition(oversized.message == History.tooLarge && oversized.storedCount == initialCount)
stage("ordinary follow-up")
precondition(oversized.capture(board) && oversized.message.isEmpty)
print("64 KiB, multibyte, manual, formatted and background size warning checks passed")
