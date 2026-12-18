import SwiftUI
import PrtopBarCore

/// The rows that changed since the popover last showed them, each as its
/// state before and after: what happened while you were away, at a glance.
struct ChangesView: View {
    var rows: [Row]
    var changeOf: (Row) -> ChangeTracker.Change?
    var open: (URL) -> Void

    static let shown = 4

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(Color.accentColor).frame(width: 6, height: 6)
                Text("SINCE YOU LAST LOOKED")
                    .font(.system(size: 10.5, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
            }
            ForEach(rows.prefix(Self.shown)) { row in
                ChangeLine(row: row, change: changeOf(row))
                    .contentShape(Rectangle())
                    .onTapGesture { if let url = row.url { open(url) } }
            }
            if rows.count > Self.shown {
                Text("and \(rows.count - Self.shown) more, marked below")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 12)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.accentColor.opacity(0.07))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(0.25), lineWidth: 1)
        )
        .padding(.vertical, 4)
    }

    static func height(for count: Int) -> CGFloat {
        let lines = min(count, shown) + (count > shown ? 1 : 0)
        return 44 + CGFloat(lines) * 26
    }
}

private struct ChangeLine: View {
    var row: Row
    var change: ChangeTracker.Change?

    var body: some View {
        HStack(spacing: 7) {
            PRLabel(row: row)
                .frame(width: 118, alignment: .leading)
            if let glyph = change?.previousGlyph, let status = change?.previousStatus {
                Text("\(glyph) \(Self.state(status))")
                    .foregroundStyle(.secondary)
                Image(systemName: "arrow.right")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(.secondary)
            } else {
                Text("new")
                    .font(.system(size: 10.5, weight: .semibold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().strokeBorder(Color.secondary.opacity(0.5)))
            }
            Text("\(row.glyph) \(row.statusParts.state)")
                .fontWeight(row.mark == .act ? .semibold : .regular)
            if change?.isMerge(of: row) == true {
                Text("merged")
                    .font(.system(size: 10.5, weight: .semibold))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.primary.opacity(0.08)))
            }
            Text(TitleParts(row.title).subject)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 0)
            if let time = change?.at {
                Text(time.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(.tertiary)
            }
        }
        .font(.system(size: 12.5))
        .frame(height: 22)
    }

    private static func state(_ status: String) -> String {
        status.split(separator: ",").first.map { String($0) } ?? status
    }
}
