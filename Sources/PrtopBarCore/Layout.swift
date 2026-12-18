import Foundation

/// A block of the popover: the open merge requests of one mark, or the merged
/// ones on their way to production.
public struct ReportSection: Hashable, Identifiable, Sendable {
    public enum Kind: Hashable, Sendable {
        case open(Mark)
        case production
    }

    public var kind: Kind
    public var rows: [Row]

    public var id: Kind { kind }

    public var title: String {
        switch kind {
        case .open(let mark): mark.title
        case .production: "On the way to production"
        }
    }
}

extension Report {
    /// Open merge requests by mark, heaviest first, then the merged ones. Empty
    /// blocks are left out; rows keep prtop's order inside a block, a stacked
    /// merge request under the one it builds on.
    public var sections: [ReportSection] {
        var sections = Mark.allCases.compactMap { mark -> ReportSection? in
            let rows = openRows.filter { $0.mark == mark }
            return rows.isEmpty ? nil : ReportSection(kind: .open(mark), rows: Row.stacked(rows))
        }
        if !mergedRows.isEmpty {
            sections.append(ReportSection(kind: .production, rows: mergedRows))
        }
        return sections
    }

    /// How many open merge requests carry each mark.
    public var countsByMark: [Mark: Int] {
        Dictionary(grouping: openRows, by: \.mark).mapValues(\.count)
    }

    /// One line for the menu bar item's tooltip.
    public var summary: String {
        let counts = countsByMark
        var parts = Mark.allCases.compactMap { mark in
            counts[mark].map { "\($0) \(mark.shortTitle)" }
        }
        if !mergedRows.isEmpty {
            parts.append("\(mergedRows.count) to production")
        }
        for host in unreachableHosts.sorted() {
            parts.append("\(host) unreachable")
        }
        return parts.isEmpty ? "No open merge requests" : parts.joined(separator: " · ")
    }
}

extension Row {
    /// `rows` with each stacked merge request, one merging into another's source
    /// branch in the same repository, right under that one and one level deeper.
    /// The rest keep their order, as in prtop's table.
    public static func stacked(_ rows: [Row]) -> [Row] {
        func key(_ row: Row, _ branch: String?) -> String? {
            guard let repo = row.prParts?.repo, let branch else { return nil }
            return "\(repo)\u{0}\(branch)"
        }
        var sources: [String: Int] = [:]
        for (i, row) in rows.enumerated() {
            if let source = key(row, row.sourceBranch), sources[source] == nil {
                sources[source] = i
            }
        }
        var children: [Int: [Int]] = [:]
        var roots: [Int] = []
        for (i, row) in rows.enumerated() {
            if let target = key(row, row.targetBranch), let parent = sources[target] {
                children[parent, default: []].append(i)
            } else {
                roots.append(i)
            }
        }
        var out: [Row] = []
        var placed = Set<Int>()
        func place(_ i: Int, _ depth: Int) {
            guard placed.insert(i).inserted else { return }
            var row = rows[i]
            row.depth = depth
            out.append(row)
            for child in children[i] ?? [] {
                place(child, depth + 1)
            }
        }
        // Merge requests stacked on one another in a loop have no root: the first
        // stands in for it.
        for i in roots + Array(rows.indices) {
            place(i, 0)
        }
        return out
    }
}

/// A merge request title, split the way the popover sets it: a draft marker
/// and a Conventional Commits prefix apart from the subject.
public struct TitleParts: Equatable, Sendable {
    public var isDraft: Bool
    public var prefix: String?
    public var subject: String

    private static let draft = #/^\s*(?:Draft:|\[Draft\]|\(Draft\)|WIP:)\s*/#.ignoresCase()
    private static let conventional = #/^([A-Za-z]+(?:\([^)]*\))?!?):\s+(.+)$/#

    public init(_ title: String) {
        var rest = Substring(title)
        isDraft = false
        if let match = rest.prefixMatch(of: Self.draft) {
            isDraft = true
            rest = rest[match.range.upperBound...]
        }
        if let match = rest.wholeMatch(of: Self.conventional) {
            prefix = String(match.1)
            subject = String(match.2)
        } else {
            prefix = nil
            subject = String(rest)
        }
    }
}
