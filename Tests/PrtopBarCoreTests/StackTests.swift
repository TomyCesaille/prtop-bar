import Foundation
import Testing
@testable import PrtopBarCore

private func branch(_ pr: String, _ source: String, onto target: String = "main", mark: Mark = .people) -> Row {
    var made = row(pr, mark: mark)
    made.sourceBranch = source
    made.targetBranch = target
    return made
}

private func layout(_ rows: [Row]) -> [String] {
    rows.map { "\($0.pr ?? "-")@\($0.depth)" }
}

struct StackTests {
    @Test func aStackedMergeRequestSitsRightUnderTheOneItBuildsOn() {
        let rows = Row.stacked([branch("web!1", "sso"), branch("web!2", "theme"), branch("web!3", "sso-ui", onto: "sso")])
        #expect(layout(rows) == ["web!1@0", "web!3@1", "web!2@0"])
    }

    @Test func eachLevelOfAStackSitsOneDeeper() {
        let rows = Row.stacked([branch("web!3", "c", onto: "b"), branch("web!2", "b", onto: "a"), branch("web!1", "a")])
        #expect(layout(rows) == ["web!1@0", "web!2@1", "web!3@2"])
    }

    @Test func aBranchOfTheSameNameInAnotherRepositoryIsNoStack() {
        let rows = Row.stacked([branch("web!1", "sso"), branch("api!2", "sso-api", onto: "sso")])
        #expect(layout(rows) == ["web!1@0", "api!2@0"])
    }

    @Test func mergeRequestsStackedInALoopAreAllListedUnderTheFirst() {
        let rows = Row.stacked([branch("web!1", "a", onto: "b"), branch("web!2", "b", onto: "a")])
        #expect(layout(rows) == ["web!1@0", "web!2@1"])
    }

    @Test func aStackSplitAcrossTwoMarksStaysInEachSection() {
        let split = report(branch("web!2", "sso-ui", onto: "sso", mark: .act), branch("web!1", "sso"))
        #expect(split.sections.map { layout($0.rows) } == [["web!2@0"], ["web!1@0"]])
    }

    @Test func theDemoStacksTheGrpcBumpOnTheIdnaBumpOnceBothAreOnYou() throws {
        let first = try Fixture.report("demo-1").sections.flatMap(\.rows)
        #expect(first.allSatisfy { $0.depth == 0 })
        let second = try Fixture.report("demo-2").sections[0].rows
        #expect(layout(second).prefix(2) == ["api!2547@0", "api!2549@1"])
    }

    @Test func aReportSavedWithoutBranchesStillReads() throws {
        let json = #"{"action_needed":false,"show_task":false,"rows":[{"mark":"~","title":"t","pr":"web!1","url":null,"glyph":"👀","status":"awaiting review","status_url":null,"task":null,"task_url":null,"merged":false}]}"#
        let old = try Report.decode(Data(json.utf8))
        #expect(old.rows[0].targetBranch == nil)
        #expect(old.sections[0].rows[0].depth == 0)
    }
}
