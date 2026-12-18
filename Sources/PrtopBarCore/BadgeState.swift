import Foundation

/// What the menu bar item shows, before any drawing.
public struct BadgeState: Equatable, Sendable {
    public enum Problem: Equatable, Sendable {
        /// prtop itself failed: no report this fetch.
        case fetchFailed
        /// A forge did not answer; its merge requests are missing.
        case unreachable
    }

    /// Open merge requests.
    public var openCount: Int
    /// Open merge requests on you.
    public var actionCount: Int
    /// A row changed since the popover last showed it.
    public var hasUnseen: Bool
    public var problem: Problem?

    public init(openCount: Int = 0, actionCount: Int = 0, hasUnseen: Bool = false, problem: Problem? = nil) {
        self.openCount = openCount
        self.actionCount = actionCount
        self.hasUnseen = hasUnseen
        self.problem = problem
    }

    /// The badge for the latest good report, and the error of the latest fetch if
    /// it failed. A failed fetch keeps the previous counts on show.
    public init(report: Report?, tracker: ChangeTracker, fetchFailed: Bool) {
        let open = report?.openRows ?? []
        self.init(
            openCount: open.count,
            actionCount: open.filter { $0.mark == .act }.count,
            hasUnseen: report.map(tracker.hasUnseen) ?? false,
            problem: fetchFailed ? .fetchFailed : (report?.unreachableHosts.isEmpty == false ? .unreachable : nil)
        )
    }

    /// The item's text, for VoiceOver and for a menu bar too narrow for the image.
    public var accessibilityLabel: String {
        var parts = ["\(openCount) open merge request\(openCount == 1 ? "" : "s")"]
        if actionCount > 0 {
            parts.append("\(actionCount) on you")
        }
        if hasUnseen {
            parts.append("changes you have not seen")
        }
        switch problem {
        case .fetchFailed: parts.append("prtop failed")
        case .unreachable: parts.append("a forge is unreachable")
        case nil: break
        }
        return parts.joined(separator: ", ")
    }
}
