import SwiftUI
import PrtopBarCore

struct RowView: View {
    var row: Row
    var unseen: Bool
    var change: ChangeTracker.Change?
    var showsTask: Bool
    var selected: Bool
    var open: (URL) -> Void

    @State private var hovering = false
    @State private var hoveringStatus = false

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Color.accentColor)
                .frame(width: 6, height: 6)
                .opacity(unseen ? 1 : 0)
                .accessibilityHidden(!unseen)
                .accessibilityLabel("Changed")
            if row.depth > 0 {
                StackElbow()
                    .padding(.leading, CGFloat(row.depth - 1) * Theme.stackIndent)
            }
            MarkBadge(mark: row.mark)
            title
                .frame(maxWidth: .infinity, alignment: .leading)
            if showsTask {
                task.frame(width: Theme.taskColumn, alignment: .leading)
            }
            PRLabel(row: row)
                .frame(width: Theme.prColumn, alignment: .leading)
            status
                .frame(width: Theme.statusColumn, alignment: .leading)
        }
        .padding(.leading, 6)
        .padding(.trailing, 10)
        .frame(height: Theme.rowHeight)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(background)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(selected ? 0.8 : 0), lineWidth: 1.5)
        )
        .contentShape(Rectangle())
        .onHover { inside in
            hovering = inside
            (inside ? NSCursor.pointingHand : NSCursor.arrow).set()
        }
        .onTapGesture { if let url = row.url { open(url) } }
        .help(tooltip)
        .contextMenu { menu }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isLink)
        .accessibilityHint(row.depth > 0 ? "Stacked on the merge request above" : "")
    }

    private var background: Color {
        if hovering || selected { return Color.primary.opacity(0.08) }
        if unseen { return Color.accentColor.opacity(0.10) }
        return .clear
    }

    private var title: some View {
        let parts = TitleParts(row.title)
        let subject = Text(parts.subject)
            .foregroundStyle(parts.isDraft ? Color.secondary : Color.primary)
            .fontWeight(unseen ? .semibold : .regular)
        let line = parts.prefix.map { Text("\($0): ").foregroundStyle(.secondary) + subject } ?? subject
        return line
            .font(.system(size: 13))
            .lineLimit(1)
            .truncationMode(.tail)
    }

    @ViewBuilder private var task: some View {
        if let task = row.task {
            Text(task)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.tail)
                .underline(row.taskURL != nil && hovering)
                .onTapGesture { if let url = row.taskURL ?? row.url { open(url) } }
        } else {
            Text("—").foregroundStyle(.quaternary)
        }
    }

    private var status: some View {
        let parts = row.statusParts
        return HStack(spacing: 5) {
            Text(row.glyph)
                .font(.system(size: 13))
                .frame(width: 18)
            Text(parts.state)
                .font(.system(size: 12.5, weight: row.mark == .act ? .semibold : .regular))
                .foregroundStyle(row.mark == .running ? Color.secondary : Color.primary)
                .underline(row.statusURL != nil && hoveringStatus)
                .lineLimit(1)
                .layoutPriority(1)
            ForEach(parts.qualifiers, id: \.self) { Tag(text: $0) }
            if row.statusURL != nil {
                Image(systemName: "arrow.up.forward.square")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .onHover { hoveringStatus = $0 }
        .onTapGesture { if let url = row.statusURL ?? row.url { open(url) } }
    }

    private var tooltip: String {
        var lines = [row.title]
        if let change {
            let time = change.at.formatted(date: .omitted, time: .shortened)
            if let glyph = change.previousGlyph, let status = change.previousStatus {
                lines.append("Changed at \(time), was \(glyph) \(status)")
            } else {
                lines.append("Appeared at \(time)")
            }
        }
        if row.statusURL != nil {
            lines.append("Click the status to open the production trigger")
        }
        return lines.joined(separator: "\n")
    }

    @ViewBuilder private var menu: some View {
        if let url = row.url {
            Button("Open Merge Request") { open(url) }
        }
        if let url = row.statusURL {
            Button("Open Production Trigger") { open(url) }
        }
        if let url = row.taskURL {
            Button("Open Task") { open(url) }
        }
        Divider()
        if let url = row.url {
            Button("Copy Link") { copy(url.absoluteString) }
        }
        if let pr = row.pr {
            Button("Copy \(pr)") { copy(pr) }
        }
        Button("Copy Title") { copy(row.title) }
    }

    private func copy(_ text: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }
}

/// The line from the row above turning into a stacked merge request: it merges
/// into that one's branch.
private struct StackElbow: View {
    var body: some View {
        Canvas { context, size in
            let x = size.width / 2
            let y = size.height / 2
            var path = Path()
            path.move(to: CGPoint(x: x, y: 0))
            path.addLine(to: CGPoint(x: x, y: y - 4))
            path.addQuadCurve(to: CGPoint(x: x + 4, y: y), control: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: size.width, y: y))
            context.stroke(
                path, with: .color(.secondary),
                style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round)
            )
        }
        .frame(width: Theme.badgeWidth)
        .accessibilityHidden(true)
    }
}
