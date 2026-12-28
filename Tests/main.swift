import AppKit

let pb = NSPasteboard.withUniqueName()
defer { pb.releaseGlobally() }
let h = History()
func put(_ s: String) {
  pb.clearContents()
  pb.setString(s, forType: .string)
  h.capture(pb, force: true)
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
h.capture(pb, force: true)
precondition(!h.items.contains { $0.title == "secret" })
let bitmap = NSBitmapImageRep(
  bitmapDataPlanes: nil, pixelsWide: 100, pixelsHigh: 50, bitsPerSample: 8, samplesPerPixel: 4,
  hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
for (f, t) in [(NSBitmapImageRep.FileType.png, NSPasteboard.PasteboardType.png), (.tiff, .tiff)] {
  let d = bitmap.representation(using: f, properties: [:])!
  pb.clearContents()
  pb.setData(d, forType: t)
  h.capture(pb, force: true)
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
h.capture(pb, force: true)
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
let testClip = Clip(
  id: "ocr", title: "Image", origin: "Test",
  data: sample.representation(using: .png, properties: [:]), type: .png)
h.insert(testClip)
var result = ""
h.recognize(testClip) { result = $0.title }
let end = Date().addingTimeInterval(20)
while h.recognizing && Date() < end { RunLoop.main.run(until: Date().addingTimeInterval(0.05)) }
precondition(result.contains("RIPPLE TEST"))
print("Passed rich and plain text, code recognition, multiword filter and on-device OCR")
