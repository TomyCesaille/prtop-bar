import Foundation
import Testing
@testable import PrtopBarCore

@Suite struct ReadingPrtop {
    @Test func everyFieldOfPrtopsJsonIsRead() throws {
        let demo = try Fixture.report("demo-1")
        let sso = try #require(demo.rows.first)
        #expect(sso.mark == .act)
        #expect(sso.pr == "web!1931")
        #expect(sso.url?.absoluteString == "https://gitlab.example.com/acme/web/-/merge_requests/1931")
        #expect(sso.glyph == "✅")
        #expect(sso.status == "mergeable, approved")
        #expect(sso.task == "PROJ-150 Single sign-on")
        #expect(sso.taskURL?.absoluteString == "https://jira.example.com/browse/PROJ-150")
        #expect(!sso.merged)
        #expect(demo.actionNeeded)
    }

    @Test func aProductionTriggerKeepsItsLink() throws {
        let trigger = try #require(Fixture.report("demo-1").mergedRows.first { $0.mark == .act })
        #expect(trigger.status == "awaiting prod trigger")
        #expect(trigger.statusURL != nil)
    }

    @Test func anUnreachableForgeIsNeitherOpenNorMerged() throws {
        let outage = try Fixture.report("unreachable")
        #expect(outage.unreachableHosts == ["gitlab.example.com"])
        #expect(outage.openRows.map(\.pr) == ["worker!812"])
        #expect(outage.mergedRows.isEmpty)
    }

    @Test func theStatusSplitsIntoItsStateAndQualifiers() {
        let parts = row("web!1", status: "CI running, approved, auto-merge").statusParts
        #expect(parts.state == "CI running")
        #expect(parts.qualifiers == ["approved", "auto-merge"])
    }

    @Test func thePrSplitsIntoRepositoryAndNumber() {
        let parts = row("web!42").prParts
        #expect(parts?.repo == "web")
        #expect(parts?.number == "!42")
    }

    @Test func theTaskColumnShowsOnlyWhenARowHasATask() throws {
        var demo = try Fixture.report("demo-1")
        #expect(demo.showsTaskColumn)
        demo.rows = demo.rows.map { var row = $0; row.task = nil; return row }
        #expect(!demo.showsTaskColumn)
    }
}

@Suite struct PopoverLayout {
    @Test func openMergeRequestsGroupByMarkHeaviestFirstThenProduction() throws {
        let kinds = try Fixture.report("demo-1").sections.map(\.kind)
        #expect(kinds == [.open(.act), .open(.answer), .open(.people), .open(.running), .production])
    }

    @Test func emptyBlocksAreLeftOut() {
        let kinds = report(row("web!1"), row("web!2", mark: .running)).sections.map(\.kind)
        #expect(kinds == [.open(.people), .open(.running)])
    }

    @Test func theTooltipCountsEachMarkAndNamesAnOutage() throws {
        #expect(try Fixture.report("demo-1").summary == "2 on you · 1 to look at · 2 waiting · 1 running · 2 to production")
        #expect(try Fixture.report("unreachable").summary == "1 running · gitlab.example.com unreachable")
        #expect(report().summary == "No open merge requests")
    }
}

@Suite struct Titles {
    @Test(arguments: [
        ("feat(dashboard): chart the click rate", false, "feat(dashboard)", "chart the click rate"),
        ("Draft: fix(console): link a login", true, "fix(console)", "link a login"),
        ("[Draft] chore!: drop Python 3.12", true, "chore!", "drop Python 3.12"),
        ("Update the README", false, nil, "Update the README"),
        ("Draft: Update the README", true, nil, "Update the README"),
    ] as [(String, Bool, String?, String)])
    func aTitleSplitsIntoDraftPrefixAndSubject(title: String, draft: Bool, prefix: String?, subject: String) {
        #expect(TitleParts(title) == TitleParts(isDraft: draft, prefix: prefix, subject: subject))
    }
}

extension TitleParts {
    init(isDraft: Bool, prefix: String?, subject: String) {
        self.init("")
        self.isDraft = isDraft
        self.prefix = prefix
        self.subject = subject
    }
}
