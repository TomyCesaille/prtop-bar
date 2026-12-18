import Foundation
import Testing
@testable import PrtopBarCore

enum Fixture {
    static func report(_ name: String) throws -> Report {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures"))
        return try Report.decode(Data(contentsOf: url))
    }
}

func row(
    _ pr: String, mark: Mark = .people, glyph: String = "👀", status: String = "awaiting review",
    merged: Bool = false, host: String = "git.example.com", title: String? = nil
) -> Row {
    let number = pr.split(separator: "!").last ?? ""
    return Row(
        mark: mark, title: title ?? "feat: change \(pr)", pr: pr,
        url: URL(string: "https://\(host)/acme/\(pr.split(separator: "!")[0])/-/merge_requests/\(number)"),
        glyph: glyph, status: status, merged: merged
    )
}

func unreachable(_ host: String = "git.example.com") -> Row {
    Row(mark: .act, title: host, pr: nil, url: URL(string: "https://\(host)"), glyph: "🔌",
        status: "instance unreachable")
}

func report(_ rows: Row...) -> Report {
    Report(actionNeeded: rows.contains { $0.mark == .act && !$0.merged }, showTask: false, rows: rows)
}

let mergeable = (mark: Mark.act, glyph: "✅", status: "mergeable, approved")
let t0 = Date(timeIntervalSince1970: 1_800_000_000)
