import AppKit

let output = CommandLine.arguments.dropFirst().first ?? "dist/ScrollAnchor.iconset"
let outputURL = URL(fileURLWithPath: output, isDirectory: true)
try FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)

let sizes = [16, 32, 128, 256, 512]
for size in sizes {
    for scale in [1, 2] {
        let suffix = scale == 1 ? "" : "@2x"
        let name = "icon_\(size)x\(size)\(suffix).png"
        let data = drawIcon(pixels: size * scale)
        try data.write(to: outputURL.appendingPathComponent(name))
    }
}

private func drawIcon(pixels: Int) -> Data {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ), let context = NSGraphicsContext(bitmapImageRep: bitmap) else {
        fatalError("Could not allocate a \(pixels) pixel icon")
    }

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.cgContext.clear(CGRect(x: 0, y: 0, width: pixels, height: pixels))
    let scale = CGFloat(pixels) / 100
    context.cgContext.scaleBy(x: scale, y: scale)
    drawTile()
    drawScrollMark()
    NSGraphicsContext.restoreGraphicsState()

    guard let png = bitmap.representation(using: .png, properties: [:]) else {
        fatalError("Could not encode a \(pixels) pixel icon")
    }
    return png
}

private func drawTile() {
    let bounds = NSRect(x: 6, y: 7, width: 88, height: 88)
    let tile = NSBezierPath(roundedRect: bounds, xRadius: 21, yRadius: 21)

    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0.025, 0.03, 0.12).withAlphaComponent(0.36)
    shadow.shadowOffset = NSSize(width: 0, height: -2)
    shadow.shadowBlurRadius = 4
    shadow.set()
    color(0.12, 0.13, 0.37).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGradient(colors: [
        color(0.40, 0.39, 0.91),
        color(0.16, 0.19, 0.56),
        color(0.08, 0.10, 0.27)
    ])?.draw(in: tile, angle: -58)

    NSGraphicsContext.saveGraphicsState()
    tile.addClip()
    NSGradient(
        starting: color(0.79, 0.74, 1).withAlphaComponent(0.38),
        ending: NSColor.clear
    )?.draw(in: NSRect(x: -27, y: 10, width: 131, height: 112), relativeCenterPosition: .zero)
    NSGraphicsContext.restoreGraphicsState()

    let edge = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.6, dy: 0.6), xRadius: 20.5, yRadius: 20.5)
    color(0.84, 0.87, 1).withAlphaComponent(0.28).setStroke()
    edge.lineWidth = 1.2
    edge.stroke()
}

private func drawScrollMark() {
    let mouse = NSBezierPath(roundedRect: NSRect(x: 29, y: 23, width: 42, height: 56), xRadius: 21, yRadius: 21)
    color(0.07, 0.09, 0.30).withAlphaComponent(0.30).setFill()
    mouse.fill()
    color(0.94, 0.96, 1).setStroke()
    mouse.lineWidth = 6
    mouse.stroke()

    // A vertical two-headed arrow doubles as the scroll wheel.
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: 50, y: 37))
    arrow.line(to: NSPoint(x: 50, y: 65))
    arrow.move(to: NSPoint(x: 43, y: 58))
    arrow.line(to: NSPoint(x: 50, y: 65))
    arrow.line(to: NSPoint(x: 57, y: 58))
    arrow.move(to: NSPoint(x: 43, y: 44))
    arrow.line(to: NSPoint(x: 50, y: 37))
    arrow.line(to: NSPoint(x: 57, y: 44))
    arrow.lineWidth = 4.5
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    color(0.62, 1, 0.84).setStroke()
    arrow.stroke()
}

private func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat) -> NSColor {
    NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
}
