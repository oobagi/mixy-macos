import AppKit

// Draw every Finder size from the same vector as the menu bar template.
func icon(pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let context = NSGraphicsContext.current!.cgContext
    let scale = CGFloat(pixels) / 128
    context.scaleBy(x: scale, y: scale)

    let tile = NSBezierPath(roundedRect: CGRect(x: 12, y: 12, width: 104, height: 104),
                            xRadius: 24, yRadius: 24)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -1.4 * scale), blur: 3 * scale,
                      color: NSColor.black.withAlphaComponent(0.24).cgColor)
    NSColor.systemTeal.setFill()
    tile.fill()
    context.restoreGState()
    NSGradient(colors: [
        NSColor(srgbRed: 0.02, green: 0.39, blue: 0.46, alpha: 1),
        NSColor(srgbRed: 0.05, green: 0.58, blue: 0.54, alpha: 1),
        NSColor(srgbRed: 0.15, green: 0.8, blue: 0.71, alpha: 1)
    ])!.draw(in: tile, angle: 75)
    tile.addClip()
    NSColor.white.withAlphaComponent(0.24).setStroke()
    tile.lineWidth = 2
    tile.stroke()

    context.translateBy(x: 64, y: 64)
    context.scaleBy(x: 3.5, y: 3.5)
    context.translateBy(x: -11, y: -9)
    NSColor.white.setStroke()
    MixyMark.wavePath().stroke()
    return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let suffix = scale == 1 ? "" : "@2x"
        let name = ".build/Mixy.iconset/icon_\(size)x\(size)\(suffix).png"
        try icon(pixels: size * scale).write(to: URL(fileURLWithPath: name))
    }
}
