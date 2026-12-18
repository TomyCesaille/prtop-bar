import SwiftUI
import PrtopBarCore

struct HeaderView: View {
    @ObservedObject var store: Store
    var refresh: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 7) {
                PrtopMarkView(height: 14)
                Text("Merge requests")
                    .font(.system(size: 13.5, weight: .semibold))
            }
            Spacer(minLength: 12)
            if let report = store.report {
                HStack(spacing: 6) {
                    let counts = report.countsByMark
                    ForEach(Mark.allCases, id: \.self) { mark in
                        if let count = counts[mark] {
                            CountChip(count: count, label: mark.shortTitle) { MarkBadge(mark: mark, size: 13) }
                        }
                    }
                    if !report.mergedRows.isEmpty {
                        CountChip(count: report.mergedRows.count, label: "to production") {
                            Image(systemName: "shippingbox").font(.system(size: 10, weight: .semibold))
                        }
                    }
                }
            }
            Button(action: refresh) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .semibold))
                    .rotationEffect(.degrees(store.isFetching ? 360 : 0))
                    .animation(
                        store.isFetching ? .linear(duration: 1).repeatForever(autoreverses: false) : .default,
                        value: store.isFetching
                    )
            }
            .buttonStyle(.borderless)
            .help("Fetch now (⌘R)")
            .disabled(store.isFetching)
        }
        .padding(.horizontal, 14)
        .frame(height: 42)
    }
}

struct CountChip<Icon: View>: View {
    var count: Int
    var label: String
    @ViewBuilder var icon: () -> Icon

    var body: some View {
        HStack(spacing: 5) {
            icon()
            Text("\(count)")
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
        }
        .padding(.leading, 5)
        .padding(.trailing, 8)
        .padding(.vertical, 3)
        .background(Capsule().fill(Color.primary.opacity(0.06)))
    }
}

struct FooterView: View {
    @ObservedObject var store: Store
    var actions: PopoverActions

    @AppStorage(Settings.Key.interval) private var interval = 30
    @AppStorage(Settings.Key.banners) private var banners = true
    @AppStorage(Settings.Key.bannerSound) private var bannerSound = false
    @AppStorage(Settings.Key.hotKey) private var hotKey = true

    var body: some View {
        HStack(spacing: 10) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                Text(freshness(at: context.date))
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if banners && store.bannersBlocked {
                Button(action: actions.openNotificationSettings) {
                    Label("Banners blocked", systemImage: "bell.slash")
                        .font(.system(size: 11.5))
                }
                .buttonStyle(.borderless)
                .help("macOS turned PrtopBar's notifications off. Click to open Notifications in System Settings.")
            } else {
                Toggle(isOn: $banners) {
                    Image(systemName: banners ? "bell.fill" : "bell.slash")
                }
                .toggleStyle(.button)
                .buttonStyle(.borderless)
                .help(banners ? "Banners on: one when a merge request turns to you" : "Banners off")
            }
            Menu {
                Picker("Fetch Every", selection: $interval) {
                    ForEach(Settings.intervals, id: \.seconds) { Text($0.label).tag($0.seconds) }
                }
                Toggle("Banner When a Merge Request Turns to You", isOn: $banners)
                Toggle("Play a Sound With Banners", isOn: $bannerSound)
                    .disabled(!banners)
                Toggle("Open With \(HotKey.defaultLabel) From Anywhere", isOn: $hotKey)
                Divider()
                Button("Set the prtop Command…", action: actions.editCommand)
                Button("Open prtop in Terminal", action: actions.openInTerminal)
                Divider()
                Button("Quit PrtopBar", action: actions.quit)
            } label: {
                Image(systemName: "gearshape")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.horizontal, 14)
        .frame(height: 34)
    }

    private func freshness(at now: Date) -> String {
        if let started = store.fetchStartedAt {
            let seconds = Int(now.timeIntervalSince(started))
            return seconds >= 3 ? "Fetching… (\(seconds) s)" : "Fetching…"
        }
        guard let fetched = store.lastFetched else { return "Not fetched yet" }
        var text = "Updated \(fetched.formatted(date: .omitted, time: .standard))"
        if let next = store.nextFetch, next > now {
            text += " · next in \(Int(next.timeIntervalSince(now).rounded())) s"
        }
        if store.error != nil {
            text += " · last fetch failed"
        }
        return text
    }
}
