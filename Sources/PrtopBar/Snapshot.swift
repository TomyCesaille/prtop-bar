import AppKit
import PrtopBarCore
import SwiftUI

/// `PrtopBar --snapshot <folder>` draws the popover and the menu bar item from
/// prtop's made-up merge requests into PNGs, for the README and for a look at a
/// change without a forge.
@MainActor
enum Snapshot {
    static func write(to folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let now = Date()
        let actions = PopoverActions(
            open: { _ in }, refresh: {}, editCommand: {}, openInTerminal: {}, openNotificationSettings: {}, quit: {}
        )

        // The second step of the demo, on top of the first: a merge and an
        // approval the user has not looked at yet.
        let day = Store(source: DemoSource(), stateURL: nil)
        day.apply(try! DemoData.report(0), at: now.addingTimeInterval(-95))
        day.apply(try! DemoData.report(1), at: now.addingTimeInterval(-12))
        day.nextFetch = now.addingTimeInterval(18)

        let outage = Store(source: DemoSource(), stateURL: nil)
        outage.apply(try! DemoData.report(0), at: now.addingTimeInterval(-95))
        outage.apply(try! Report.decode(Data(DemoData.unreachable.utf8)), at: now.addingTimeInterval(-4))

        let failed = Store(source: DemoSource(), stateURL: nil)
        failed.fail("prtop not found: sh: prtop: command not found")

        let empty = Store(source: DemoSource(), stateURL: nil)
        empty.apply(Report(actionNeeded: false, showTask: false, rows: []), at: now.addingTimeInterval(-3))

        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            render(popover(day, actions), appearance: appearance, to: folder.appendingPathComponent("popover-\(name).png"))
            render(icons, appearance: appearance, to: folder.appendingPathComponent("menu-bar-\(name).png"))
        }
        render(popover(outage, actions), appearance: .aqua, to: folder.appendingPathComponent("popover-outage.png"))
        render(popover(failed, actions), appearance: .aqua, to: folder.appendingPathComponent("popover-failed.png"))
        render(popover(empty, actions), appearance: .aqua, to: folder.appendingPathComponent("popover-empty.png"))
        print("wrote \(folder.path)")
    }

    private static func popover(_ store: Store, _ actions: PopoverActions) -> some View {
        PopoverView(store: store, actions: actions)
            .background(Color(nsColor: .windowBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .padding(16)
    }

    private static let states: [(String, BadgeState, Bool)] = [
        ("Before the first fetch", BadgeState(), false),
        ("Nothing on you", BadgeState(openCount: 9), true),
        ("2 on you", BadgeState(openCount: 11, actionCount: 2), true),
        ("2 on you, a change not seen yet", BadgeState(openCount: 11, actionCount: 2, hasUnseen: true), true),
        ("A forge does not answer", BadgeState(openCount: 1, actionCount: 0, problem: .unreachable), true),
        ("prtop failed", BadgeState(openCount: 11, actionCount: 2, problem: .fetchFailed), true),
    ]

    private static var icons: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(states, id: \.0) { label, badge, loaded in
                HStack(spacing: 16) {
                    Image(nsImage: StatusIcon.image(for: badge, loaded: loaded))
                        .renderingMode(.template)
                        .foregroundStyle(.primary)
                        .frame(width: 96, height: 24, alignment: .leading)
                        .padding(.horizontal, 10)
                        .background(RoundedRectangle(cornerRadius: 5).fill(Color.primary.opacity(0.06)))
                    Text(label).font(.system(size: 12.5)).foregroundStyle(.secondary)
                }
            }
        }
        .padding(18)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private static func render<V: View>(_ view: V, appearance name: NSAppearance.Name, to url: URL) {
        let appearance = NSAppearance(named: name)
        let host = NSHostingView(rootView: view)
        host.appearance = appearance
        let window = NSWindow(
            contentRect: CGRect(origin: .zero, size: host.fittingSize),
            styleMask: [.borderless], backing: .buffered, defer: false
        )
        window.appearance = appearance
        window.contentView = host
        host.frame = CGRect(origin: .zero, size: host.fittingSize)
        host.layoutSubtreeIfNeeded()
        guard let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: bitmap)
        try? bitmap.representation(using: .png, properties: [:])?.write(to: url)
    }
}
