import AppKit
import PrtopBarCore
import SwiftUI

/// `PrtopBar --snapshot <folder>` draws the popover and the menu bar item from
/// prtop's made-up merge requests into PNGs, for the README and for a look at a
/// change without a forge. `hero-*.png` shows the popover open under its item
/// in a drawn menu bar, and `banner-*.png` the banner for the merge request
/// that turns to the user, with no one's real menu bar or desktop in them.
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
        var turned: [Row] = []
        day.onTurnedToYou = { turned += $0 }
        day.apply(try! DemoData.report(0), at: now.addingTimeInterval(-95))
        day.apply(try! DemoData.report(1), at: now.addingTimeInterval(-12))
        let banner = BannerContent.banners(for: turned)[0]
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
            render(
                MenuBarScene(store: day, actions: actions, now: now, dark: appearance == .darkAqua),
                appearance: appearance, to: folder.appendingPathComponent("hero-\(name).png")
            )
            render(
                BannerScene(badge: day.badge, banner: banner, now: now, dark: appearance == .darkAqua),
                appearance: appearance, to: folder.appendingPathComponent("banner-\(name).png")
            )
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

/// A desktop with a menu bar: Finder's menus, then PrtopBar's item, highlighted
/// as when its popover is open, a few system items and the clock. The popover
/// hangs under the item, its arrow pointing at it.
@MainActor
private struct MenuBarScene: View {
    let store: Store
    let actions: PopoverActions
    let now: Date
    let dark: Bool

    private static let arrow = CGSize(width: 22, height: 10)

    var body: some View {
        VStack(spacing: 0) {
            MenuBar(badge: store.badge, now: now, dark: dark, highlighted: true, menus: true)
            PopoverView(store: store, actions: actions)
                .background(Color(nsColor: .windowBackgroundColor))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(dark ? 0.18 : 0.1), lineWidth: 0.5)
                )
                .shadow(color: .black.opacity(dark ? 0.5 : 0.22), radius: 22, y: 10)
                .padding(.top, Self.arrow.height + 1)
                .padding([.horizontal, .bottom], 36)
        }
        .overlayPreferenceValue(ItemBounds.self) { anchor in
            GeometryReader { proxy in
                if let anchor {
                    let item = proxy[anchor]
                    Arrow()
                        .fill(Color(nsColor: .windowBackgroundColor))
                        .frame(width: Self.arrow.width, height: Self.arrow.height + 1)
                        .position(x: item.midX, y: MenuBar.height + 1 + (Self.arrow.height + 1) / 2)
                }
            }
        }
        .background(Wallpaper(dark: dark))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// The top right corner of the same desktop, a banner showing under the menu bar.
private struct BannerScene: View {
    let badge: BadgeState
    let banner: BannerContent
    let now: Date
    let dark: Bool

    var body: some View {
        VStack(spacing: 0) {
            MenuBar(badge: badge, now: now, dark: dark, highlighted: false, menus: false)
            NotificationBanner(content: banner, dark: dark)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 10)
                .padding(.horizontal, 12)
                .padding(.bottom, 36)
        }
        .frame(width: 560)
        .background(Wallpaper(dark: dark))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// The menu bar: optionally Finder's menus, then PrtopBar's item, a few system
/// items and the clock.
private struct MenuBar: View {
    static let height: CGFloat = 24

    let badge: BadgeState
    let now: Date
    let dark: Bool
    let highlighted: Bool
    let menus: Bool

    var body: some View {
        HStack(spacing: 18) {
            if menus {
                Text("Finder").fontWeight(.bold)
                ForEach(["File", "Edit", "View", "Go", "Window", "Help"], id: \.self) { Text($0) }
            }
            Spacer(minLength: 24)
            Image(nsImage: StatusIcon.image(for: badge))
                .renderingMode(.template)
                .padding(.horizontal, 7)
                .frame(height: 22)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color.primary.opacity(highlighted ? 0.16 : 0))
                )
                .anchorPreference(key: ItemBounds.self, value: .bounds) { $0 }
                .padding(.trailing, -6)
            Image(systemName: "battery.75percent")
            Image(systemName: "wifi")
            Image(systemName: "magnifyingglass")
            Image(systemName: "switch.2")
            Text(Self.clock.string(from: now))
        }
        .font(.system(size: 13))
        .foregroundStyle(.primary)
        .padding(.horizontal, 14)
        .frame(height: Self.height)
        .background(dark ? Color.black.opacity(0.32) : Color.white.opacity(0.5))
    }

    private static let clock: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "EEE MMM d  HH:mm"
        return formatter
    }()
}

/// A notification banner as macOS draws one: the app icon, the title, the body.
private struct NotificationBanner: View {
    let content: BannerContent
    let dark: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(nsImage: Self.icon)
                .resizable()
                .frame(width: 38, height: 38)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text(content.title).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Spacer(minLength: 8)
                    Text("now").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Text(content.body).font(.system(size: 13)).lineLimit(2)
            }
        }
        .padding(.vertical, 11)
        .padding(.horizontal, 12)
        .frame(width: 356)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(dark ? Color(white: 0.16).opacity(0.94) : Color(white: 0.98).opacity(0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.primary.opacity(dark ? 0.18 : 0.08), lineWidth: 0.5)
        )
        .shadow(color: .black.opacity(dark ? 0.45 : 0.18), radius: 14, y: 6)
    }

    private static let icon: NSImage = {
        let rep = PrtopMark.appIcon(side: 128)
        let image = NSImage(size: CGSize(width: 128, height: 128))
        image.addRepresentation(rep)
        return image
    }()
}

private struct Wallpaper: View {
    let dark: Bool

    var body: some View {
        LinearGradient(
            colors: dark
                ? [Color(red: 0.13, green: 0.16, blue: 0.24), Color(red: 0.05, green: 0.06, blue: 0.09)]
                : [Color(red: 0.80, green: 0.86, blue: 0.95), Color(red: 0.93, green: 0.90, blue: 0.86)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }
}

private struct ItemBounds: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

private struct Arrow: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.minY), control: CGPoint(x: rect.midX - rect.width * 0.18, y: rect.maxY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.midX + rect.width * 0.18, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
