import Foundation
import Testing
@testable import PrtopBarCore

@Suite struct Changes {
    @Test func theFirstFetchEverIsABaselineWithNothingUnseenAndNoBanner() {
        var tracker = ChangeTracker()
        let first = report(row("web!1", mark: mergeable.mark, glyph: mergeable.glyph, status: mergeable.status))
        #expect(tracker.update(with: first, at: t0).isEmpty)
        #expect(!tracker.hasUnseen(in: first))
    }

    @Test func anMrTurningMergeableIsUnseenAndCallsForABanner() {
        var tracker = ChangeTracker()
        tracker.update(with: report(row("web!1")), at: t0)
        let mergeableNow = report(row("web!1", mark: mergeable.mark, glyph: mergeable.glyph, status: mergeable.status))
        let banners = tracker.update(with: mergeableNow, at: t0 + 30)
        #expect(banners.map(\.pr) == ["web!1"])
        #expect(tracker.hasUnseen(in: mergeableNow))
        #expect(tracker.change(of: mergeableNow.rows[0]) == ChangeTracker.Change(
            previousGlyph: "👀", previousStatus: "awaiting review", previousMerged: false, at: t0 + 30
        ))
    }

    @Test func anMrStillOnYouCallsForNoSecondBanner() {
        var tracker = ChangeTracker()
        tracker.update(with: report(row("web!1")), at: t0)
        let conflicts = report(row("web!1", mark: .act, glyph: "💥", status: "conflicts"))
        tracker.update(with: conflicts, at: t0 + 30)
        let failed = report(row("web!1", mark: .act, glyph: "❌", status: "CI failed"))
        #expect(tracker.update(with: failed, at: t0 + 60).isEmpty)
        #expect(tracker.hasUnseen(in: failed))
    }

    @Test func anMrOnAutoMergeIsOnAMachineAndCallsForNoBanner() {
        var tracker = ChangeTracker()
        tracker.update(with: report(row("web!1")), at: t0)
        let auto = report(row("web!1", mark: .running, glyph: "✅", status: "mergeable, approved, auto-merge"))
        #expect(tracker.update(with: auto, at: t0 + 30).isEmpty)
    }

    @Test func aNewMrOnYouCallsForABanner() {
        var tracker = ChangeTracker()
        tracker.update(with: report(), at: t0)
        let conflicts = report(row("web!2", mark: .act, glyph: "💥", status: "conflicts"))
        #expect(tracker.update(with: conflicts, at: t0 + 30).map(\.pr) == ["web!2"])
        #expect(tracker.change(of: conflicts.rows[0])?.previousStatus == nil)
    }

    @Test func aMergedMrAwaitingItsProdTriggerCallsForNoBanner() {
        var tracker = ChangeTracker()
        tracker.update(with: report(row("web!1")), at: t0)
        let trigger = report(row("web!1", mark: .act, glyph: "🚀", status: "awaiting prod trigger", merged: true))
        #expect(tracker.update(with: trigger, at: t0 + 30).isEmpty)
        #expect(tracker.hasUnseen(in: trigger))
    }

    @Test func showingThePopoverMarksEveryRowSeen() {
        var tracker = ChangeTracker()
        tracker.update(with: report(), at: t0)
        let fresh = report(row("web!1"), row("web!2"))
        tracker.update(with: fresh, at: t0 + 30)
        #expect(tracker.hasUnseen(in: fresh))
        tracker.markSeen(fresh)
        #expect(!tracker.hasUnseen(in: fresh))
    }

    @Test func aRowThatLeavesIsForgotten() {
        var tracker = ChangeTracker()
        tracker.update(with: report(row("web!1")), at: t0)
        tracker.update(with: report(), at: t0 + 30)
        let back = report(row("web!1"))
        tracker.update(with: back, at: t0 + 60)
        #expect(tracker.hasUnseen(in: back))
    }

    @Test func anOutageNeitherForgetsTheForgesRowsNorRereadsThemAsNew() {
        var tracker = ChangeTracker()
        let before = report(row("web!1", mark: .act, glyph: "💥", status: "conflicts"),
                            row("cli!2", host: "github.com"))
        tracker.update(with: before, at: t0)
        tracker.update(with: report(unreachable(), row("cli!2", host: "github.com")), at: t0 + 30)
        #expect(tracker.update(with: before, at: t0 + 60).isEmpty)
        #expect(!tracker.hasUnseen(in: before))
    }

    @Test func theUnreachableRowItselfIsNeverUnseen() {
        var tracker = ChangeTracker()
        tracker.update(with: report(), at: t0)
        let outage = report(unreachable())
        tracker.update(with: outage, at: t0 + 30)
        #expect(!tracker.hasUnseen(in: outage))
    }

    @Test func itSurvivesARestart() throws {
        var tracker = ChangeTracker()
        tracker.update(with: report(row("web!1")), at: t0)
        let restored = try JSONDecoder().decode(ChangeTracker.self, from: JSONEncoder().encode(tracker))
        #expect(restored == tracker)
    }

    @Test func theDemoStoryReadsAsADayOfChanges() throws {
        var tracker = ChangeTracker()
        tracker.update(with: try Fixture.report("demo-1"), at: t0)
        let second = try Fixture.report("demo-2")
        // The bump gets its approval and turns mergeable; the SSO change merges.
        #expect(tracker.update(with: second, at: t0 + 30).map(\.pr) == ["api!2547"])
        let unseen = second.rows.filter(tracker.isUnseen).map(\.pr)
        #expect(Set(unseen) == ["api!2547", "web!1931"])
        let sso = try #require(second.rows.first { $0.pr == "web!1931" })
        #expect(tracker.change(of: sso)?.isMerge(of: sso) == true)
        let bump = try #require(second.rows.first { $0.pr == "api!2547" })
        #expect(tracker.change(of: bump)?.isMerge(of: bump) == false)
    }
}

@Suite struct MenuBarBadge {
    @Test func itCountsOpenMrsAndTheOnesOnYou() throws {
        let demo = try Fixture.report("demo-1")
        var tracker = ChangeTracker()
        tracker.update(with: demo, at: t0)
        let badge = BadgeState(report: demo, tracker: tracker, fetchFailed: false)
        #expect(badge == BadgeState(openCount: 6, actionCount: 2, hasUnseen: false, problem: nil))
        #expect(badge.accessibilityLabel == "6 open merge requests, 2 on you")
    }

    @Test func anOutageAndAFailedFetchAreProblemsOfTheirOwn() throws {
        let outage = try Fixture.report("unreachable")
        let tracker = ChangeTracker()
        #expect(BadgeState(report: outage, tracker: tracker, fetchFailed: false).problem == .unreachable)
        #expect(BadgeState(report: outage, tracker: tracker, fetchFailed: true).problem == .fetchFailed)
        #expect(BadgeState(report: nil, tracker: tracker, fetchFailed: true).openCount == 0)
    }
}
