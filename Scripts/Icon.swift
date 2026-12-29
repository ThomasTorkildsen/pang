import AppKit

// A pointer with a lightning-bolt tail. Coordinates use a top-left origin.
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
for size in [16, 32, 128, 256, 512] {
    for scale in 1...2 {
        let pixels = size * scale
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: bitmap)!
        NSGraphicsContext.current = context
        let cg = context.cgContext
        cg.translateBy(x: 0, y: CGFloat(pixels))
        cg.scaleBy(x: CGFloat(pixels)/100, y: -CGFloat(pixels)/100)
        let base = NSBezierPath(roundedRect: CGRect(x: 9, y: 9, width: 82, height: 82),
                                xRadius: 19, yRadius: 19)
        cg.saveGState()
        cg.setShadow(offset: CGSize(width: 0, height: -2), blur: 3, color: NSColor.black.withAlphaComponent(0.3).cgColor)
        NSColor.black.setFill()
        base.fill()
        cg.restoreGState()
        NSGradient(starting: NSColor(srgbRed: 0.89, green: 1, blue: 0.52, alpha: 1),
                   ending: NSColor(srgbRed: 0.61, green: 0.91, blue: 0.13, alpha: 1))!.draw(in: base, angle: 75)
        let mark = NSBezierPath()
        mark.move(to: CGPoint(x: 28, y: 23))
        for (x, y) in [(75, 48), (53, 52), (67, 63), (44, 79), (52, 64), (42, 58), (33, 68)] {
            mark.line(to: CGPoint(x: x, y: y))
        }
        mark.close()
        mark.lineJoinStyle = .round
        mark.lineWidth = 2.5
        NSColor(srgbRed: 0.08, green: 0.09, blue: 0.09, alpha: 1).set()
        mark.fill()
        mark.stroke()
        context.flushGraphics()
        NSGraphicsContext.current = nil
        let suffix = scale == 2 ? "@2x" : ""
        let name = "icon_\(size)x\(size)\(suffix).png"
        try bitmap.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
