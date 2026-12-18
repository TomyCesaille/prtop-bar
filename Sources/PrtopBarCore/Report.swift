import Foundation

/// Whose move it is, as prtop's mark column says it. The order is prtop's: the
/// heaviest mark first.
public enum Mark: String, Codable, CaseIterable, Comparable, Sendable {
    case act = "!"
    case answer = "?"
    case people = "~"
    case running = "."

    public static func < (lhs: Mark, rhs: Mark) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }

    public var title: String {
        switch self {
        case .act: "On you"
        case .answer: "To look at"
        case .people: "Waiting on others"
        case .running: "Running"
        }
    }

    public var shortTitle: String {
        switch self {
        case .act: "on you"
        case .answer: "to look at"
        case .people: "waiting"
        case .running: "running"
        }
    }
}

/// One row of `prtop --json`.
public struct Row: Codable, Hashable, Identifiable, Sendable {
    public var mark: Mark
    public var title: String
    public var pr: String?
    public var url: URL?
    public var glyph: String
    public var status: String
    public var statusURL: URL?
    public var task: String?
    public var taskURL: URL?
    public var merged: Bool
    /// What an open merge request merges from and into.
    public var sourceBranch: String?
    public var targetBranch: String?
    /// How many merge requests of its section it is stacked on, one above the other.
    public var depth = 0

    enum CodingKeys: String, CodingKey {
        case mark, title, pr, url, glyph, status, task, merged
        case statusURL = "status_url"
        case taskURL = "task_url"
        case sourceBranch = "source_branch"
        case targetBranch = "target_branch"
    }

    public init(
        mark: Mark, title: String, pr: String?, url: URL?, glyph: String, status: String,
        statusURL: URL? = nil, task: String? = nil, taskURL: URL? = nil, merged: Bool = false,
        sourceBranch: String? = nil, targetBranch: String? = nil
    ) {
        self.mark = mark
        self.title = title
        self.pr = pr
        self.url = url
        self.glyph = glyph
        self.status = status
        self.statusURL = statusURL
        self.task = task
        self.taskURL = taskURL
        self.merged = merged
        self.sourceBranch = sourceBranch
        self.targetBranch = targetBranch
    }

    public var id: String { url?.absoluteString ?? "\(pr ?? "")|\(title)" }

    /// A row standing in for a forge that did not answer: it has no merge request.
    public var isUnreachable: Bool { pr == nil }

    /// What a change to the row is judged on.
    public var signature: String { "\(mark.rawValue)|\(glyph)|\(status)|\(merged)" }

    /// The repository half of `repo!number`, and the `!number` half.
    public var prParts: (repo: String, number: String)? {
        guard let pr, let bang = pr.lastIndex(of: "!") else { return nil }
        return (String(pr[..<bang]), String(pr[bang...]))
    }

    /// The Status label's first part, the state, apart from the qualifiers after
    /// it: `mergeable, approved, auto-merge` gives `mergeable` and
    /// `[approved, auto-merge]`.
    public var statusParts: (state: String, qualifiers: [String]) {
        let parts = status.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard let state = parts.first else { return ("", []) }
        return (state, Array(parts.dropFirst()))
    }

    public var hasAutoMerge: Bool { statusParts.qualifiers.contains("auto-merge") }
}

/// The whole of `prtop --json`.
public struct Report: Codable, Hashable, Sendable {
    public var actionNeeded: Bool
    public var showTask: Bool
    public var rows: [Row]

    enum CodingKeys: String, CodingKey {
        case rows
        case actionNeeded = "action_needed"
        case showTask = "show_task"
    }

    public init(actionNeeded: Bool, showTask: Bool, rows: [Row]) {
        self.actionNeeded = actionNeeded
        self.showTask = showTask
        self.rows = rows
    }

    public static func decode(_ data: Data) throws -> Report {
        try JSONDecoder().decode(Report.self, from: data)
    }

    /// Open merge requests, the rows standing in for an unreachable forge left out.
    public var openRows: [Row] { rows.filter { !$0.merged && !$0.isUnreachable } }

    /// Merged merge requests on their way to production.
    public var mergedRows: [Row] { rows.filter(\.merged) }

    public var unreachableRows: [Row] { rows.filter(\.isUnreachable) }

    /// The hosts that did not answer this fetch.
    public var unreachableHosts: Set<String> {
        Set(unreachableRows.compactMap { $0.url?.host() })
    }

    /// The Task column is worth its width only when a row has a task.
    public var showsTaskColumn: Bool { showTask && rows.contains { $0.task != nil } }
}
