import AppKit
import SwiftUI

/// prtop's mark, from its favicon: the letters `pr` and a bar, on a 32-unit
/// grid where y grows downward. The glyph spans x 6.5–27.5 and y 9.2–25.5.
enum PrtopMark {
    static let glyphBounds = CGRect(x: 5.2, y: 9.2, width: 22.3, height: 17.6)
    static let strokeWidth: CGFloat = 2.6
    static let bar = CGRect(x: 23.2, y: 9.2, width: 4.3, height: 10.6)
    static let barRadius: CGFloat = 0.8

    /// The letters, to be stroked with round caps and joins.
    static var letters: CGPath {
        let path = CGMutablePath()
        // p: the stem, then the bowl.
        path.move(to: CGPoint(x: 6.5, y: 10.5))
        path.addLine(to: CGPoint(x: 6.5, y: 25.5))
        path.move(to: CGPoint(x: 6.5, y: 13.8))
        path.addCurve(to: CGPoint(x: 10.1, y: 10.5), control1: CGPoint(x: 6.5, y: 11.8), control2: CGPoint(x: 8.1, y: 10.5))
        path.addCurve(to: CGPoint(x: 13.7, y: 14.1), control1: CGPoint(x: 12.1, y: 10.5), control2: CGPoint(x: 13.7, y: 12.0))
        path.addLine(to: CGPoint(x: 13.7, y: 15.7))
        path.addCurve(to: CGPoint(x: 10.1, y: 19.3), control1: CGPoint(x: 13.7, y: 17.8), control2: CGPoint(x: 12.1, y: 19.3))
        path.addCurve(to: CGPoint(x: 6.5, y: 16.0), control1: CGPoint(x: 8.1, y: 19.3), control2: CGPoint(x: 6.5, y: 18.0))
        // r: the stem, then the shoulder.
        path.move(to: CGPoint(x: 17.6, y: 10.5))
        path.addLine(to: CGPoint(x: 17.6, y: 19.3))
        path.move(to: CGPoint(x: 17.6, y: 14.2))
        path.addCurve(to: CGPoint(x: 21.3, y: 10.5), control1: CGPoint(x: 17.6, y: 11.9), control2: CGPoint(x: 19.0, y: 10.5))
        return path
    }

    /// Draws the glyph into `rect` of a y-down context, the bar in `barColor`.
    static func draw(in context: CGContext, rect: CGRect, letterColor: CGColor, barColor: CGColor) {
        let scale = min(rect.width / glyphBounds.width, rect.height / glyphBounds.height)
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.minY)
        context.scaleBy(x: scale, y: scale)
        context.translateBy(x: -glyphBounds.minX, y: -glyphBounds.minY)
        context.setLineWidth(strokeWidth)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.setStrokeColor(letterColor)
        context.addPath(letters)
        context.strokePath()
        context.setFillColor(barColor)
        context.addPath(CGPath(roundedRect: bar, cornerWidth: barRadius, cornerHeight: barRadius, transform: nil))
        context.fillPath()
        context.restoreGState()
    }

    /// The glyph as a template image `height` points tall, for the menu bar.
    static func templateImage(height: CGFloat) -> NSImage {
        let size = CGSize(width: ceil(height * glyphBounds.width / glyphBounds.height), height: height)
        let image = NSImage(size: size, flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            draw(in: context, rect: rect, letterColor: .black, barColor: .black)
            return true
        }
        image.isTemplate = true
        return image
    }

    /// The app icon: the mark on a dark rounded square, `side` pixels wide.
    static func appIcon(side: CGFloat) -> NSBitmapImageRep {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(side), pixelsHigh: Int(side), bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0
        )!
        NSGraphicsContext.saveGraphicsState()
        let graphics = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.current = graphics
        let context = graphics.cgContext
        context.translateBy(x: 0, y: side)
        context.scaleBy(x: 1, y: -1)
        // macOS icons keep a margin around a rounded square, 824 of 1024.
        let inset = side * 100 / 1024
        let square = CGRect(x: inset, y: inset, width: side - 2 * inset, height: side - 2 * inset)
        context.addPath(CGPath(roundedRect: square, cornerWidth: square.width * 0.225, cornerHeight: square.width * 0.225, transform: nil))
        context.setFillColor(CGColor(red: 0.102, green: 0.102, blue: 0.102, alpha: 1))
        context.fillPath()
        let glyphWidth = square.width * 0.6
        let glyphHeight = glyphWidth * glyphBounds.height / glyphBounds.width
        let glyph = CGRect(
            x: square.midX - glyphWidth / 2, y: square.midY - glyphHeight / 2, width: glyphWidth, height: glyphHeight
        )
        draw(
            in: context, rect: glyph,
            letterColor: CGColor(red: 1, green: 1, blue: 1, alpha: 1),
            barColor: CGColor(red: 0.941, green: 0.894, blue: 0.259, alpha: 1)
        )
        NSGraphicsContext.restoreGraphicsState()
        return rep
    }
}

/// The mark as a SwiftUI view, the letters in the foreground style and the bar
/// in prtop's orange.
struct PrtopMarkView: View {
    var height: CGFloat = 15

    var body: some View {
        Canvas { context, size in
            let bounds = PrtopMark.glyphBounds
            let scale = min(size.width / bounds.width, size.height / bounds.height)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -bounds.minX, y: -bounds.minY)
            context.stroke(
                Path(PrtopMark.letters), with: .foreground,
                style: StrokeStyle(lineWidth: PrtopMark.strokeWidth, lineCap: .round, lineJoin: .round)
            )
            context.fill(
                Path(roundedRect: PrtopMark.bar, cornerRadius: PrtopMark.barRadius),
                with: .color(Theme.orange)
            )
        }
        .frame(width: height * PrtopMark.glyphBounds.width / PrtopMark.glyphBounds.height, height: height)
        .accessibilityHidden(true)
    }
}
