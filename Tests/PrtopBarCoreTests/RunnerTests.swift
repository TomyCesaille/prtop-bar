import Foundation
import Testing
@testable import PrtopBarCore

@Suite struct RunningPrtop {
    let path = ShellPath.merge(nil, home: NSHomeDirectory())

    func script(_ body: String) throws -> String {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("prtop-\(UUID().uuidString)")
        try "#!/bin/sh\n\(body)\n".write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return url.path
    }

    @Test func itReadsTheReportPrtopPrints() async throws {
        let demo = try #require(Bundle.module.url(forResource: "demo-1", withExtension: "json", subdirectory: "Fixtures"))
        let command = try script("cat '\(demo.path)'")
        let report = try await PrtopRunner(command: command, path: path).fetch()
        #expect(report.rows.count == 8)
    }

    @Test func itPassesJsonToPrtop() async throws {
        let command = try script(#"[ "$1" = --json ] && echo '{"action_needed":false,"show_task":false,"rows":[]}'"#)
        #expect(try await PrtopRunner(command: command, path: path).fetch().rows.isEmpty)
    }

    @Test func aPrtopWithoutJsonSaysToUpdate() async throws {
        let command = try script("echo 'prtop: error: unrecognized arguments: --json' >&2; exit 2")
        await #expect(throws: PrtopError.noJSON) { try await PrtopRunner(command: command, path: path).fetch() }
    }

    @Test func aFailedFetchGivesPrtopsLastErrorLine() async throws {
        let command = try script("echo 'prtop: git.example.com: connection refused' >&2; exit 1")
        await #expect(throws: PrtopError.failed(code: 1, message: "git.example.com: connection refused")) {
            try await PrtopRunner(command: command, path: path).fetch()
        }
    }

    @Test func aMissingPrtopSaysSo() async throws {
        await #expect(throws: PrtopError.self) {
            try await PrtopRunner(command: "prtop-that-does-not-exist", path: "/usr/bin:/bin").fetch()
        }
        do {
            _ = try await PrtopRunner(command: "prtop-that-does-not-exist", path: "/usr/bin:/bin").fetch()
        } catch let error as PrtopError {
            guard case .notFound = error else { Issue.record("expected notFound, got \(error)"); return }
        }
    }

    @Test func outputThatIsNotJsonIsUnreadable() async throws {
        let command = try script("echo 'not json'")
        await #expect(throws: PrtopError.unreadable("not json")) {
            try await PrtopRunner(command: command, path: path).fetch()
        }
    }

    @Test func aHungPrtopTimesOut() async throws {
        let command = try script("exec sleep 30")
        await #expect(throws: PrtopError.timedOut(seconds: 1)) {
            try await PrtopRunner(command: command, path: path, timeout: 1).fetch()
        }
    }
}

@Suite struct FindingPrtop {
    @Test func thePathIsReadBetweenTheMarkersWhateverTheShellPrints() {
        let output = "Welcome back!\n__PRTOP_BAR_PATH__/a/bin:/b/bin__PRTOP_BAR_PATH__\n"
        #expect(ShellPath.parse(output) == "/a/bin:/b/bin")
        #expect(ShellPath.parse("no markers") == nil)
    }

    @Test func theUsualInstallFoldersFollowTheShellsPathOnce() {
        let path = ShellPath.merge("/opt/homebrew/bin:/custom/bin", home: "/Users/me")
        #expect(path == "/opt/homebrew/bin:/custom/bin:/Users/me/.local/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin")
    }

    @Test func theLoginShellIsAsked() {
        let path = ShellPath.probe(shell: "/bin/sh")
        #expect(path?.contains("/bin") == true)
    }
}
