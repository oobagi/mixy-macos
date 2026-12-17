import AppKit

enum MixyMark {
    // A continuous waveform with two peaks forming the M.
    static func wavePath() -> NSBezierPath {
        let wave = NSBezierPath()
        wave.lineWidth = 2.6
        wave.lineCapStyle = .round
        wave.lineJoinStyle = .round
        wave.move(to: NSPoint(x: 1.5, y: 6))
        wave.line(to: NSPoint(x: 2.7, y: 6))
        wave.curve(to: NSPoint(x: 6.5, y: 15),
                   controlPoint1: NSPoint(x: 4.8, y: 6),
                   controlPoint2: NSPoint(x: 4.4, y: 15))
        wave.curve(to: NSPoint(x: 11, y: 3),
                   controlPoint1: NSPoint(x: 8.9, y: 15),
                   controlPoint2: NSPoint(x: 8.6, y: 3))
        wave.curve(to: NSPoint(x: 15.5, y: 15),
                   controlPoint1: NSPoint(x: 13.4, y: 3),
                   controlPoint2: NSPoint(x: 13.1, y: 15))
        wave.curve(to: NSPoint(x: 19.3, y: 6),
                   controlPoint1: NSPoint(x: 17.6, y: 15),
                   controlPoint2: NSPoint(x: 17.2, y: 6))
        wave.line(to: NSPoint(x: 20.5, y: 6))
        return wave
    }

    static let menuIcon = icon(badge: false)
    static let updateIcon = icon(badge: true)

    private static func icon(badge: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
            NSColor.black.setStroke()
            wavePath().stroke()
            if badge {
                let dot = NSRect(x: 17, y: 13, width: 5, height: 5)
                NSGraphicsContext.saveGraphicsState()
                NSBezierPath(ovalIn: dot.insetBy(dx: -1.3, dy: -1.3)).addClip()
                NSGraphicsContext.current?.cgContext.clear(dot.insetBy(dx: -2, dy: -2))
                NSColor.black.setFill()
                NSBezierPath(ovalIn: dot).fill()
                NSGraphicsContext.restoreGraphicsState()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
