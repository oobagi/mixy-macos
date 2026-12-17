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

    static let menuIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
            NSColor.black.setStroke()
            wavePath().stroke()
            return true
        }
        image.isTemplate = true
        return image
    }()
}
