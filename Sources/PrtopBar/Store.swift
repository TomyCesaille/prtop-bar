import Foundation
import PrtopBarCore

protocol ReportSource: Sendable {
    func fetch() async throws -> Report
}

/// prtop itself, found through the user's login shell PATH.
final class LivePrtop: ReportSource, @unchecked Sendable {
    private let lock = NSLock()
    private var path: String?

    func fetch() async throws -> Report {
        let path = await resolvedPath()
        return try await PrtopRunner(command: Settings.command, path: path).fetch()
    }

    private func resolvedPath() async -> String {
        if let path = lock.withLock({ self.path }) {
            return path
        }
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        let probed = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                continuation.resume(returning: ShellPath.probe(shell: shell))
            }
        }
        let path = ShellPath.merge(probed, home: NSHomeDirectory())
        lock.withLock { self.path = path }
        return path
    }
}

/// prtop's made-up merge requests, one step of their story per fetch.
final class DemoSource: ReportSource, @unchecked Sendable {
    private let lock = NSLock()
    private var step = 0

    func fetch() async throws -> Report {
        try await Task.sleep(for: .milliseconds(800))
        let index = lock.withLock {
            defer { step = min(step + 1, DemoData.stages.count - 1) }
            return step
        }
        return try DemoData.report(index)
    }
}

/// The latest report, the fetch under way, and what the user has seen.
@MainActor
final class Store: ObservableObject {
    @Published private(set) var report: Report?
    @Published private(set) var lastFetched: Date?
    @Published private(set) var error: String?
    @Published private(set) var fetchStartedAt: Date?
    @Published private(set) var tracker = ChangeTracker()
    @Published var nextFetch: Date?
    /// Banners are on here but turned off for PrtopBar in System Settings.
    @Published var bannersBlocked = false

    /// Called whenever the badge may have changed.
    var onUpdate: (() -> Void)?
    /// Called with the open merge requests that just turned to the user.
    var onTurnedToYou: (([Row]) -> Void)?

    private let source: ReportSource
    private let stateURL: URL?

    init(source: ReportSource, stateURL: URL?) {
        self.source = source
        self.stateURL = stateURL
        load()
    }

    var isFetching: Bool { fetchStartedAt != nil }

    var badge: BadgeState {
        BadgeState(report: report, tracker: tracker, fetchFailed: error != nil)
    }

    func refresh() {
        guard fetchStartedAt == nil else { return }
        fetchStartedAt = Date()
        onUpdate?()
        Task {
            do {
                apply(try await source.fetch(), at: Date())
            } catch {
                fail((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
            }
            fetchStartedAt = nil
            onUpdate?()
        }
    }

    func apply(_ report: Report, at date: Date) {
        let turned = tracker.update(with: report, at: date)
        self.report = report
        lastFetched = date
        error = nil
        save()
        if !turned.isEmpty {
            onTurnedToYou?(turned)
        }
    }

    /// The fetch failed; the previous report stays on show.
    func fail(_ message: String) {
        error = message
    }

    /// The popover showed every row as it stands.
    func markSeen() {
        guard let report, tracker.hasUnseen(in: report) else { return }
        tracker.markSeen(report)
        save()
        onUpdate?()
    }

    func isUnseen(_ row: Row) -> Bool { tracker.isUnseen(row) }

    // MARK: Persistence

    private struct Saved: Codable {
        var report: Report?
        var lastFetched: Date?
        var tracker: ChangeTracker
    }

    private func load() {
        guard let stateURL, let data = try? Data(contentsOf: stateURL),
              let saved = try? JSONDecoder().decode(Saved.self, from: data) else { return }
        report = saved.report
        lastFetched = saved.lastFetched
        tracker = saved.tracker
    }

    private func save() {
        guard let stateURL else { return }
        let saved = Saved(report: report, lastFetched: lastFetched, tracker: tracker)
        guard let data = try? JSONEncoder().encode(saved) else { return }
        try? FileManager.default.createDirectory(
            at: stateURL.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try? data.write(to: stateURL, options: .atomic)
    }

    static var defaultStateURL: URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("PrtopBar/state.json")
    }
}
