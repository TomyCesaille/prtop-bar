import Foundation

/// The words of a banner for merge requests that turned to the user.
public struct BannerContent: Equatable, Sendable {
    public var id: String
    public var title: String
    public var body: String
    public var url: URL?

    /// More at once than this read as one banner listing them.
    public static let groupAbove = 3

    /// One banner per merge request, or one listing them all past `groupAbove`.
    public static func banners(for rows: [Row]) -> [BannerContent] {
        if rows.count > groupAbove {
            let body = rows.map { "\($0.pr ?? $0.title) · \($0.glyph) \($0.statusParts.state)" }
            return [BannerContent(
                id: rows.map(\.signature).joined(separator: ";"),
                title: "\(rows.count) merge requests turned to you",
                body: body.joined(separator: "\n"),
                url: nil
            )]
        }
        return rows.map { row in
            BannerContent(
                id: "\(row.id)|\(row.signature)",
                title: "\(row.pr ?? row.title) · \(row.glyph) \(row.statusParts.state)",
                body: TitleParts(row.title).subject,
                url: row.url
            )
        }
    }
}
