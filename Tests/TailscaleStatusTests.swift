import XCTest

final class TailscaleStatusTests: XCTestCase {
    private func status(_ json: String) -> TailscaleStatus { TailscaleClient.status(from: Data(json.utf8)) }

    func testReadsEveryStateTailscaleReports() {
        let expected: [String: TailscaleStatus] = [
            "Running": .running, "Starting": .starting, "Stopped": .stopped,
            "NeedsLogin": .needsLogin, "NeedsMachineAuth": .needsLogin, "NoState": .unavailable,
        ]
        for (name, value) in expected { XCTAssertEqual(status(#"{"BackendState":"\#(name)"}"#), value, name) }
    }

    func testUnreadableRepliesCountAsUnavailable() {
        XCTAssertEqual(status(""), .unavailable)
        XCTAssertEqual(status("{}"), .unavailable)
        XCTAssertEqual(status("<html>"), .unavailable)
    }

    func testOnlyUsableStatesCanBeSwitched() {
        for s in [TailscaleStatus.running, .starting, .stopped] { XCTAssertTrue(s.canToggle) }
        for s in [TailscaleStatus.needsLogin, .unavailable] { XCTAssertFalse(s.canToggle) }
    }
}
