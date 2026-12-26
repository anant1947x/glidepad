import AppKit

// Finder supplies the app and folder icons, along with their labels.
let destination = URL(fileURLWithPath: CommandLine.arguments[1])
let width = 660
let height = 388
let frame = NSRect(x: 0, y: 0, width: width, height: height)

func rgb(_ hex: Int) -> NSColor {
    NSColor(
        srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat((hex >> 8) & 255) / 255,
        blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func label(_ value: String, top: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
    let font = NSFont.systemFont(ofSize: size, weight: weight)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    let line = NSAttributedString(string: value, attributes: attrs)
    line.draw(
        at: NSPoint(
            x: round((frame.width - line.size().width) / 2), y: frame.height - top - line.size().height))
}

func render(_ scale: Int) throws {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: width * scale, pixelsHigh: height * scale,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = frame.size
    NSGraphicsContext.saveGraphicsState()
    let graphics = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = graphics
    NSGradient(colors: [rgb(0xE6E9FF), rgb(0xF6F7FE), rgb(0xDAF9F3)])!.draw(in: frame, angle: 12)

    label("Install Glidepad", top: 36, size: 30, weight: .bold, color: rgb(0x202944))
    label("Drag Glidepad into Applications.", top: 82, size: 16, weight: .regular, color: rgb(0x414D68))
    let arrow = NSBezierPath()
    let mid = frame.height - 195
    arrow.move(to: NSPoint(x: 278, y: mid - 6))
    arrow.curve(
        to: NSPoint(x: 330, y: mid + 8), controlPoint1: NSPoint(x: 307, y: mid - 6),
        controlPoint2: NSPoint(x: 330, y: mid - 10))
    arrow.curve(
        to: NSPoint(x: 309, y: mid + 8), controlPoint1: NSPoint(x: 330, y: mid + 23),
        controlPoint2: NSPoint(x: 309, y: mid + 22))
    arrow.curve(
        to: NSPoint(x: 381, y: mid), controlPoint1: NSPoint(x: 309, y: mid - 13),
        controlPoint2: NSPoint(x: 354, y: mid))
    arrow.move(to: NSPoint(x: 370, y: mid + 11))
    arrow.line(to: NSPoint(x: 381, y: mid))
    arrow.line(to: NSPoint(x: 370, y: mid - 11))
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.lineWidth = 4
    rgb(0x625EC1).setStroke()
    arrow.stroke()

    let guide = NSBezierPath(
        roundedRect: NSRect(x: 80, y: 30, width: 500, height: 44), xRadius: 14, yRadius: 14)
    NSColor.white.withAlphaComponent(0.63).setFill()
    guide.fill()
    label(
        "Open Glidepad from Applications to finish setup.", top: 327, size: 14, weight: .medium,
        color: rgb(0x394666))
    NSGraphicsContext.restoreGraphicsState()
    let name = scale == 1 ? "Backdrop.png" : "Backdrop@2x.png"
    try rep.representation(using: .png, properties: [:])!.write(to: destination.appendingPathComponent(name))
}
try render(1)
try render(2)
