import AppKit

let dir = URL(fileURLWithPath: CommandLine.arguments[1])
func paint(_ n: Int, _ name: String) throws {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let gc = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = gc
    let g = gc.cgContext
    g.scaleBy(x: CGFloat(n) / 1024, y: CGFloat(n) / 1024)
    func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
        NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: 1)
    }
    let face = NSBezierPath(
        roundedRect: CGRect(x: 79, y: 79, width: 866, height: 866), xRadius: 203, yRadius: 203)
    NSGradient(starting: color(29, 33, 58), ending: color(60, 73, 114))!.draw(in: face, angle: 70)
    color(111, 129, 174).withAlphaComponent(0.6).setStroke()
    face.lineWidth = 7
    face.stroke()
    let pad = NSBezierPath(
        roundedRect: CGRect(x: 155, y: 244, width: 714, height: 537), xRadius: 96, yRadius: 96)
    NSGradient(starting: color(154, 131, 255), ending: color(123, 246, 209))!.draw(in: pad, angle: 52)
    let inset = NSBezierPath(
        roundedRect: CGRect(x: 188, y: 277, width: 648, height: 471), xRadius: 63, yRadius: 63)
    NSGradient(starting: color(31, 35, 65), ending: color(37, 51, 82))!.draw(in: inset, angle: 68)
    let path = NSBezierPath()
    path.move(to: CGPoint(x: 282, y: 418))
    path.curve(
        to: CGPoint(x: 534, y: 540), controlPoint1: CGPoint(x: 410, y: 413),
        controlPoint2: CGPoint(x: 532, y: 458))
    path.curve(
        to: CGPoint(x: 392, y: 534), controlPoint1: CGPoint(x: 546, y: 669),
        controlPoint2: CGPoint(x: 382, y: 628))
    path.curve(
        to: CGPoint(x: 730, y: 620), controlPoint1: CGPoint(x: 408, y: 376),
        controlPoint2: CGPoint(x: 594, y: 424))
    path.lineCapStyle = .round
    path.lineWidth = 47
    color(140, 242, 220).setStroke()
    path.stroke()
    color(231, 243, 255).setFill()
    NSBezierPath(ovalIn: CGRect(x: 675, y: 565, width: 110, height: 110)).fill()
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name))
}
for n in [16, 32, 128, 256, 512] {
    try paint(n, "icon_\(n)x\(n).png")
    try paint(n * 2, "icon_\(n)x\(n)@2x.png")
}
