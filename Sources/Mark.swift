import AppKit

/// Mixy's M: one continuous waveform with two peaks, drawn in a 22 by 18 box.
enum Mark {
    static let color = NSColor(srgbRed: 0.14, green: 0.76, blue: 0.69, alpha: 1)
    static let tile = [
        NSColor(srgbRed: 0.02, green: 0.39, blue: 0.46, alpha: 1),
        NSColor(srgbRed: 0.05, green: 0.58, blue: 0.54, alpha: 1),
        NSColor(srgbRed: 0.15, green: 0.8, blue: 0.71, alpha: 1),
    ]

    static func draw(_ color: NSColor) {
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
        color.setStroke()
        wave.stroke()
    }

    static let menuIcon: NSImage = {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
            draw(.black)
            return true
        }
        image.isTemplate = true
        return image
    }()
}
