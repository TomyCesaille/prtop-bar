import AppKit
import PrtopBarCore

/// The menu bar item's image: a template, so macOS tints it for a light or dark
/// menu bar. Every state differs in shape, never in colour alone:
///
/// - prtop's mark, then the count of open merge requests;
/// - a filled pill with `!N` cut out of it while N of them are on you;
/// - a dot on the mark while a change waits to be seen;
/// - a warning symbol in place of the mark when prtop fails, a broken-link one
///   when a forge does not answer.
enum StatusIcon {
    static let height: CGFloat = 18

    static func image(for badge: BadgeState, loaded: Bool = true) -> NSImage {
        let symbol = symbolImage(for: badge.problem)
        let count = badge.openCount > 0 ? text("\(badge.openCount)", size: 13, weight: .medium) : nil
        let pill = badge.actionCount > 0 ? text("!\(badge.actionCount)", size: 11, weight: .bold) : nil

        let symbolSize = symbol.size
        let pillSize = pill.map { CGSize(width: ceil($0.size().width) + 9, height: 14) }
        let gap: CGFloat = badge.hasUnseen ? 6 : 3
        var width = symbolSize.width + 1
        if let count { width += gap + ceil(count.size().width) }
        if let pillSize { width += 5 + pillSize.width }

        let image = NSImage(size: CGSize(width: ceil(width) + 1, height: height), flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setAlpha(loaded ? 1 : 0.45)
            var x: CGFloat = 0.5
            let symbolRect = CGRect(
                x: x, y: (height - symbolSize.height) / 2, width: symbolSize.width, height: symbolSize.height
            )
            symbol.draw(in: symbolRect)
            if badge.hasUnseen {
                drawDot(in: context, near: symbolRect)
            }
            x += symbolSize.width

            if let count {
                x += gap
                let size = count.size()
                count.draw(at: CGPoint(x: x, y: (height - size.height) / 2))
                x += ceil(size.width)
            }

            if let pill, let pillSize {
                x += 5
                let rect = CGRect(x: x, y: (height - pillSize.height) / 2, width: pillSize.width, height: pillSize.height)
                context.addPath(CGPath(roundedRect: rect, cornerWidth: 4, cornerHeight: 4, transform: nil))
                context.fillPath()
                context.saveGState()
                context.setBlendMode(.destinationOut)
                let size = pill.size()
                pill.draw(at: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2))
                context.restoreGState()
            }
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = badge.accessibilityLabel
        return image
    }

    /// A dot over the mark's top right corner, ringed by a cut-out gap so it
    /// reads as apart from the mark.
    private static func drawDot(in context: CGContext, near rect: CGRect) {
        let diameter: CGFloat = 6.5
        let dot = CGRect(x: rect.maxX - diameter + 3, y: rect.maxY - diameter + 2.5, width: diameter, height: diameter)
        context.saveGState()
        context.setBlendMode(.clear)
        context.fillEllipse(in: dot.insetBy(dx: -1.5, dy: -1.5))
        context.restoreGState()
        context.fillEllipse(in: dot)
    }

    private static func symbolImage(for problem: BadgeState.Problem?) -> NSImage {
        let names: [String]
        switch problem {
        case .fetchFailed: names = ["exclamationmark.triangle"]
        case .unreachable: names = ["bolt.horizontal.circle", "wifi.exclamationmark"]
        case nil: return PrtopMark.templateImage(height: 13)
        }
        let configuration = NSImage.SymbolConfiguration(pointSize: 13.5, weight: .medium)
        for name in names {
            if let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration) {
                return image
            }
        }
        return NSImage(size: CGSize(width: 14, height: 14))
    }

    private static func text(_ string: String, size: CGFloat, weight: NSFont.Weight) -> NSAttributedString {
        NSAttributedString(string: string, attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight),
            .foregroundColor: NSColor.black,
        ])
    }
}
