import AppKit

// Render the same seven bars as Friday's voice panel at each Finder scale.
let root = URL(fileURLWithPath: CommandLine.arguments[1])
for base in [16, 32, 128, 256, 512] {
  for scale in 1...2 {
    let pixels = base * scale
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
      samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
      bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let factor = CGFloat(pixels) / 1024
    NSGraphicsContext.current!.cgContext.scaleBy(x: factor, y: factor)
    let shell = NSBezierPath(
      roundedRect: NSRect(x: 92, y: 92, width: 840, height: 840), xRadius: 188, yRadius: 188)
    NSGradient(
      starting: NSColor(red: 0.16, green: 0.18, blue: 0.3, alpha: 1),
      ending: NSColor(red: 0.02, green: 0.03, blue: 0.07, alpha: 1))!.draw(in: shell, angle: -75)
    let bars = NSBezierPath()
    for (i, height) in [126, 282, 412, 546, 346, 238, 126].enumerated() {
      bars.append(
        NSBezierPath(
          roundedRect: NSRect(
            x: CGFloat(218 + i * 88), y: 512 - CGFloat(height) / 2, width: 60,
            height: CGFloat(height)), xRadius: 30, yRadius: 30))
    }
    NSGradient(colors: [.systemIndigo, .systemCyan, .systemMint])!.draw(in: bars, angle: 70)
    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 1 ? "" : "@2x"
    try bitmap.representation(using: .png, properties: [:])!.write(
      to: root.appendingPathComponent("icon_\(base)x\(base)\(suffix).png"))
  }
}
