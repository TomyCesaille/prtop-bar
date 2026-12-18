import Foundation

/// What the user has seen of each row, and what changed since.
///
/// The first fetch ever is a baseline: everything on it counts as seen. After
/// it, a row reads as unseen until the popover has shown it in its current
/// state. A forge that does not answer freezes its rows' memory, so an outage
/// reads neither as merges nor, once it ends, as a wave of new merge requests.
public struct ChangeTracker: Codable, Equatable, Sendable {
    public struct Memory: Codable, Equatable, Sendable {
        public var signature: String
        public var mark: Mark
        public var glyph: String
        public var status: String
        public var merged: Bool?
        public var host: String?
    }

    public struct Change: Codable, Equatable, Sendable {
        /// The row's Status before the change, `nil` for a row that appeared.
        public var previousGlyph: String?
        public var previousStatus: String?
        public var previousMerged: Bool?
        public var at: Date

        public init(previousGlyph: String? = nil, previousStatus: String? = nil, previousMerged: Bool? = nil, at: Date) {
            self.previousGlyph = previousGlyph
            self.previousStatus = previousStatus
            self.previousMerged = previousMerged
            self.at = at
        }

        /// The change is the merge itself.
        public func isMerge(of row: Row) -> Bool { row.merged && previousMerged == false }
    }

    /// The rows of the latest fetch, `nil` before the first one.
    public private(set) var current: [String: Memory]?
    /// The signature each row had when the popover last showed it.
    public private(set) var seen: [String: String] = [:]
    /// The latest change of each row.
    public private(set) var changes: [String: Change] = [:]

    public init() {}

    /// Takes a fetch in, and returns the open merge requests that just turned to
    /// you: the ones to post a banner for.
    @discardableResult
    public mutating func update(with report: Report, at now: Date) -> [Row] {
        let down = report.unreachableHosts
        var next: [String: Memory] = [:]
        for row in report.rows where !row.isUnreachable {
            next[row.id] = Memory(
                signature: row.signature, mark: row.mark, glyph: row.glyph, status: row.status,
                merged: row.merged, host: row.url?.host()
            )
        }
        guard let previous = current else {
            current = next
            seen = next.mapValues(\.signature)
            return []
        }
        for (id, memory) in previous where memory.host.map(down.contains) == true && next[id] == nil {
            next[id] = memory
        }

        var turnedToYou: [Row] = []
        for row in report.rows where !row.isUnreachable {
            let before = previous[row.id]
            if before?.signature != row.signature {
                changes[row.id] = Change(
                    previousGlyph: before?.glyph, previousStatus: before?.status, previousMerged: before?.merged, at: now
                )
            }
            if !row.merged && row.mark == .act && before?.mark != .act {
                turnedToYou.append(row)
            }
        }
        current = next
        seen = seen.filter { next[$0.key] != nil }
        changes = changes.filter { next[$0.key] != nil }
        return turnedToYou
    }

    public func isUnseen(_ row: Row) -> Bool {
        guard current != nil, !row.isUnreachable else { return false }
        return seen[row.id] != row.signature
    }

    public func hasUnseen(in report: Report) -> Bool {
        report.rows.contains(where: isUnseen)
    }

    /// The popover showed every row as it stands.
    public mutating func markSeen(_ report: Report) {
        for row in report.rows where !row.isUnreachable {
            seen[row.id] = row.signature
        }
    }

    public func change(of row: Row) -> Change? {
        changes[row.id]
    }
}
