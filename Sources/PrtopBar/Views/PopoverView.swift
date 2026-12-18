import SwiftUI
import PrtopBarCore

/// What the popover asks of the app around it.
struct PopoverActions {
    var open: (URL) -> Void
    var refresh: () -> Void
    var editCommand: () -> Void
    var openInTerminal: () -> Void
    var openNotificationSettings: () -> Void
    var quit: () -> Void
}

struct PopoverView: View {
    @ObservedObject var store: Store
    var actions: PopoverActions

    @State private var selection: String?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HeaderView(store: store, refresh: actions.refresh)
            Divider()
            content
            Divider()
            FooterView(store: store, actions: actions)
        }
        .frame(width: width)
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onAppear { focused = true }
        .onKeyPress(.downArrow) { move(1); return .handled }
        .onKeyPress(.upArrow) { move(-1); return .handled }
        .onKeyPress(.return) { openSelection(); return .handled }
        .onKeyPress(characters: ["r"]) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            actions.refresh()
            return .handled
        }
    }

    private var width: CGFloat {
        store.report?.showsTaskColumn == true ? Theme.widthWithTasks : Theme.width
    }

    @ViewBuilder private var content: some View {
        if let report = store.report {
            let sections = report.sections
            let banners = bannerCount(report)
            let unseen = sections.flatMap(\.rows).filter(store.isUnseen)
            if sections.isEmpty && banners == 0 {
                EmptyStateView()
            } else {
                ScrollViewReader { proxy in
                    ScrollView(.vertical) {
                        VStack(alignment: .leading, spacing: 0) {
                            if let error = store.error {
                                Banner(symbol: "exclamationmark.triangle.fill", text: error, action: ("Retry", actions.refresh))
                            }
                            ForEach(report.unreachableRows) { row in
                                Banner(
                                    symbol: "bolt.horizontal.circle.fill",
                                    text: "\(row.title) does not answer. Its merge requests are missing until it does.",
                                    action: row.url.map { url in ("Open", { actions.open(url) }) }
                                )
                            }
                            if !unseen.isEmpty {
                                ChangesView(rows: unseen, changeOf: store.tracker.change(of:), open: actions.open)
                            }
                            ForEach(sections) { section in
                                SectionHeader(section: section)
                                ForEach(section.rows) { row in
                                    RowView(
                                        row: row,
                                        unseen: store.isUnseen(row),
                                        change: store.tracker.change(of: row),
                                        showsTask: report.showsTaskColumn,
                                        selected: selection == row.id,
                                        open: actions.open
                                    )
                                    .id(row.id)
                                }
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                    }
                    .scrollIndicators(.automatic)
                    .frame(height: min(
                        listHeight(sections, banners: banners)
                            + (unseen.isEmpty ? 0 : ChangesView.height(for: unseen.count)),
                        Theme.maxListHeight
                    ))
                    .onChange(of: selection) { _, id in
                        if let id { withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(id) } }
                    }
                }
            }
        } else if let error = store.error {
            ProblemView(message: error, retry: actions.refresh, editCommand: actions.editCommand)
        } else {
            LoadingView()
        }
    }

    private func bannerCount(_ report: Report) -> Int {
        report.unreachableRows.count + (store.error == nil ? 0 : 1)
    }

    private func listHeight(_ sections: [ReportSection], banners: Int) -> CGFloat {
        let rows = sections.reduce(0) { $0 + $1.rows.count }
        return CGFloat(rows) * Theme.rowHeight
            + CGFloat(sections.count) * Theme.sectionHeaderHeight
            + CGFloat(banners) * (Theme.bannerHeight + 6)
            + 12
    }

    private var orderedRows: [Row] {
        store.report?.sections.flatMap(\.rows) ?? []
    }

    private func move(_ step: Int) {
        let rows = orderedRows
        guard !rows.isEmpty else { return }
        let current = rows.firstIndex { $0.id == selection }
        let next = current.map { min(max($0 + step, 0), rows.count - 1) } ?? (step > 0 ? 0 : rows.count - 1)
        selection = rows[next].id
    }

    private func openSelection() {
        guard let row = orderedRows.first(where: { $0.id == selection }), let url = row.url else { return }
        actions.open(url)
    }
}

struct SectionHeader: View {
    var section: ReportSection

    var body: some View {
        HStack(spacing: 7) {
            switch section.kind {
            case .open(let mark):
                MarkBadge(mark: mark, size: 14)
            case .production:
                Image(systemName: "shippingbox")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 16)
            }
            Text(section.title.uppercased())
                .font(.system(size: 10.5, weight: .bold))
                .tracking(0.6)
            Text("\(section.rows.count)")
                .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 5)
                .padding(.vertical, 1)
                .background(Capsule().fill(Color.primary.opacity(0.07)))
            Spacer()
        }
        .foregroundStyle(.secondary)
        .padding(.leading, 20)
        .padding(.top, 10)
        .frame(height: Theme.sectionHeaderHeight, alignment: .bottom)
        .padding(.bottom, 2)
        .accessibilityAddTraits(.isHeader)
    }
}

struct Banner: View {
    var symbol: String
    var text: String
    var action: (String, () -> Void)?

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
            Text(text)
                .font(.system(size: 12.5))
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let action {
                Button(action.0, action: action.1)
                    .controlSize(.small)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: Theme.bannerHeight)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.primary.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.18), lineWidth: 1)
        )
        .padding(.vertical, 3)
    }
}

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 30, weight: .light))
                .foregroundStyle(.secondary)
            Text("All clear")
                .font(.system(size: 15, weight: .semibold))
            Text("No open merge requests or pending deploys.")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 170)
    }
}

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 10) {
            ProgressView().controlSize(.small)
            Text("Fetching your merge requests…")
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 170)
    }
}

struct ProblemView: View {
    var message: String
    var retry: () -> Void
    var editCommand: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(.secondary)
            Text("prtop did not answer")
                .font(.system(size: 15, weight: .semibold))
            Text(message)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
                .frame(maxWidth: 520)
            HStack {
                Button("Retry", action: retry)
                Button("Set the prtop Command…", action: editCommand)
            }
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }
}
