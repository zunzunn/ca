import AppKit

// Render the folded paper plane as Friday's voice panel at each Finder scale.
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
      starting: NSColor(red: 0.34, green: 0.27, blue: 0.74, alpha: 1),
      ending: NSColor(red: 0.02, green: 0.03, blue: 0.07, alpha: 1))!.draw(in: shell, angle: -75)
    let tip = NSPoint(x: 821,y: 788), crease = NSPoint(x: 383,y: 462)
    let foot = NSPoint(x: 432,y: 231), ridge = NSPoint(x: 488,y: 406)
    func face(_ points:[NSPoint],_ a:NSColor,_ b:NSColor) {
      let path = NSBezierPath()
      path.move(to:points[0])
      for pt in points.dropFirst() { path.line(to:pt) }
      path.close()
      path.lineWidth = 12
      path.lineJoinStyle = .round
      NSGradient(starting:a,ending:b)!.draw(in:path,angle:-105)
      NSColor(red:0.10,green:0.085,blue:0.26,alpha:1).setStroke()
      path.stroke()
    }
    face([tip,crease,foot,ridge],.systemIndigo,NSColor(red:0.56,green:0.45,blue:1,alpha:1))
    face([foot,ridge,NSPoint(x:570,y:366)],.systemOrange,.systemPink)
    face([tip,NSPoint(x:190,y:549),crease],.white,NSColor(red:0.68,green:0.73,blue:1,alpha:1))
    face([tip,ridge,NSPoint(x:675,y:298)],.white,NSColor(red:0.86,green:0.87,blue:1,alpha:1))
    NSGraphicsContext.restoreGraphicsState()
    let suffix = scale == 1 ? "" : "@2x"
    try bitmap.representation(using: .png, properties: [:])!.write(
      to: root.appendingPathComponent("icon_\(base)x\(base)\(suffix).png"))
  }
}
