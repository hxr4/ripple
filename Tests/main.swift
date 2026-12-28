import AppKit

let pb = NSPasteboard.withUniqueName()
defer { pb.releaseGlobally() }
let suiteName = "RippleTests." + UUID().uuidString
let prefs = UserDefaults(suiteName: suiteName)!
defer { prefs.removePersistentDomain(forName: suiteName) }
let h = History(preferences: prefs, board: pb)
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
let privacy = History(preferences: prefs, board: board)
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
precondition(privacy.items.isEmpty)
print("Passed URL credentials, individual removal, manual save and pinned expiry after reuse")

let auto = History(preferences: UserDefaults(suiteName: suiteName)!, board: board)
precondition(!auto.automatic && auto.storedCount == 0)
auto.setCapture(automatic: true, paused: false, board: board)
let restarted = History(preferences: UserDefaults(suiteName: suiteName)!, board: board)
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
precondition(!restarted.suspended && restarted.storedCount == 0 && !restarted.capture(board))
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
precondition(restarted.storedCount == 0)
restarted.setCapture(automatic: true, paused: true, board: board)
let pausedAgain = History(preferences: UserDefaults(suiteName: suiteName)!, board: board)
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
let richHistory = History(preferences: prefs, board: board)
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
