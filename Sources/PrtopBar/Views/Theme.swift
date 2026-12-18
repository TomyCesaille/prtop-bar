import SwiftUI
import PrtopBarCore

/// Okabe-Ito hues, picked to stay apart for colour-blind eyes. Colour is never
/// the only carrier of a state: each mark also differs in shape and fill.
enum Theme {
    static let vermillion = Color(red: 0.835, green: 0.369, blue: 0.0)
    static let blue = Color(red: 0.0, green: 0.447, blue: 0.698)
    static let orange = Color(red: 0.902, green: 0.624, blue: 0.0)

    static let width: CGFloat = 820
    static let widthWithTasks: CGFloat = 960
    static let rowHeight: CGFloat = 30
    /// A mark badge's width; a stacked row's elbow takes its place, under the
    /// badge of the row it builds on.
    static let badgeWidth: CGFloat = 20
    /// How far each level of a stack sits in from the one it builds on: a badge
    /// and the gap after it.
    static let stackIndent: CGFloat = badgeWidth + 8
    static let sectionHeaderHeight: CGFloat = 30
    static let bannerHeight: CGFloat = 40
    static let maxListHeight: CGFloat = 560

    static let prColumn: CGFloat = 136
    static let statusColumn: CGFloat = 262
    static let taskColumn: CGFloat = 170
}

/// The mark as a small badge: filled for `!`, outlined for `?`, tinted for `~`,
/// dashed for `.`, from heaviest to lightest like prtop's marks.
struct MarkBadge: View {
    var mark: Mark
    var size: CGFloat = 18

    var body: some View {
        ZStack {
            shape
            Text(mark.rawValue)
                .font(.system(size: size * 0.68, weight: .heavy, design: .monospaced))
                .foregroundStyle(foreground)
                .offset(y: mark == .running ? -size * 0.12 : 0)
        }
        .frame(width: size + 2, height: size)
        .accessibilityLabel(mark.title)
    }

    @ViewBuilder private var shape: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
        switch mark {
        case .act: shape.fill(Theme.vermillion)
        case .answer: shape.strokeBorder(Theme.blue, lineWidth: 1.6)
        case .people: shape.fill(Color.primary.opacity(0.10))
        case .running: shape.strokeBorder(Color.secondary.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
        }
    }

    private var foreground: Color {
        switch mark {
        case .act: .white
        case .answer: Theme.blue
        case .people: .secondary
        case .running: .secondary
        }
    }
}

/// A small rounded label for a Status qualifier: `approved`, `auto-merge`.
struct Tag: View {
    var text: String

    var body: some View {
        HStack(spacing: 3) {
            if let symbol {
                Image(systemName: symbol).font(.system(size: 8.5, weight: .bold))
            }
            Text(text).font(.system(size: 10.5, weight: .medium))
        }
        .foregroundStyle(text == "unapproved" ? .tertiary : .secondary)
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Capsule().fill(Color.primary.opacity(text == "unapproved" ? 0.04 : 0.08)))
        .fixedSize()
    }

    private var symbol: String? {
        switch text {
        case "approved": "checkmark"
        case "auto-merge": "bolt.fill"
        default: text.hasPrefix("position") ? "tram.fill" : nil
        }
    }
}

/// `repo!number`, the number set heavier.
struct PRLabel: View {
    var row: Row

    var body: some View {
        if let parts = row.prParts {
            (Text(parts.repo).foregroundStyle(.secondary) + Text(parts.number).foregroundStyle(.primary).fontWeight(.semibold))
                .font(.system(size: 11.5, design: .monospaced))
                .lineLimit(1)
                .truncationMode(.head)
        } else {
            Text("—").foregroundStyle(.tertiary)
        }
    }
}
