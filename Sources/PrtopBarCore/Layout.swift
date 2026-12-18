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
    /// blocks are left out; rows keep prtop's order inside a block.
    public var sections: [ReportSection] {
        var sections = Mark.allCases.compactMap { mark -> ReportSection? in
            let rows = openRows.filter { $0.mark == mark }
            return rows.isEmpty ? nil : ReportSection(kind: .open(mark), rows: rows)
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
