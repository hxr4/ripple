import AppKit

let dir = CommandLine.arguments[1]
for base in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let n = base * scale
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)!
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: CGFloat(n) / 1024, y: CGFloat(n) / 1024)
    func draw(_ rect: NSRect, _ radius: CGFloat, _ colors: [NSColor]) {
      let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
      NSGradient(colors: colors)!.draw(in: path, angle: -70)
      NSColor.white.withAlphaComponent(0.32).setStroke()
      path.lineWidth = 6
      path.stroke()
    }
    draw(
      NSRect(x: 96, y: 96, width: 832, height: 832), 190,
      [NSColor(white: 0.23, alpha: 1), NSColor(white: 0.085, alpha: 1)])
    let back = NSBezierPath(
      roundedRect: NSRect(x: 300, y: 388, width: 344, height: 360), xRadius: 65, yRadius: 65)
    NSColor(white: 0.67, alpha: 1).setStroke()
    back.lineWidth = 45
    back.stroke()
    let front = NSBezierPath(
      roundedRect: NSRect(x: 385, y: 270, width: 360, height: 375), xRadius: 60, yRadius: 60)
    NSColor(white: 0.15, alpha: 1).setStroke()
    front.lineWidth = 55
    front.stroke()
    NSColor.white.setFill()
    front.fill()
    for y in [407, 477] {
      NSColor(white: 0.14, alpha: 1).setFill()
      NSBezierPath(
        roundedRect: NSRect(x: 452, y: y, width: y == 407 ? 149 : 224, height: 36), xRadius: 12,
        yRadius: 12
      ).fill()
    }
    NSGraphicsContext.current = nil
    let path = dir + "/icon_\(base)x\(base)" + (scale == 2 ? "@2x" : "") + ".png"
    try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
  }
}
