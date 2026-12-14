import Supabase
import XCTest
@testable import GymSwift

final class ServerChallengeTests: XCTestCase {
    private let me = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!

    private func challenge(status: String, startsOn: String = "2026-12-21", timezone: String = "Europe/Madrid") throws -> ServerChallenge {
        let json = """
        {"id":"22222222-2222-2222-2222-222222222222","name":"Madrid Grind","weekly_target":4,"duration_weeks":8,
         "stake":"Loser buys dinner","timezone":"\(timezone)","starts_on":"\(startsOn)","code":"ABCD2345",
         "challenge_status":"\(status)","challenge_members":[
          {"user_id":null,"accepted_rules_at":"2026-12-14T21:00:00.123456+00:00","profiles":null},
          {"user_id":"33333333-3333-3333-3333-333333333333","accepted_rules_at":"2026-12-14T20:30:00+00:00","profiles":{"display_name":""}},
          {"user_id":"11111111-1111-1111-1111-111111111111","accepted_rules_at":"2026-12-14T20:00:00.5+00:00","profiles":{"display_name":"Dani"}}]}
        """
        return try PostgrestClient.Configuration.jsonDecoder.decode(ServerChallenge.self, from: Data(json.utf8))
    }

    private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    func testUpcomingChallengeCountsDaysInItsOwnTimezone() throws {
        let server = try challenge(status: "upcoming")
        // 23:30 UTC on the 19th is already the 20th in Madrid.
        let shown = try XCTUnwrap(DemoChallenge(server: server, me: me, now: at("2026-12-19T23:30:00Z")))
        XCTAssertEqual(shown.startsIn, 1)
        XCTAssertEqual(shown.currentWeek, 0)
        XCTAssertEqual(shown.code, "ABCD2345")
        XCTAssertTrue(shown.canInvite)
        XCTAssertEqual(shown.members.map(\.name), ["Dani", "New member", "Former member"])
        XCTAssertEqual(shown.me?.name, "Dani")
    }

    func testActiveChallengeKnowsItsWeekAndClosesInvites() throws {
        let server = try challenge(status: "active")
        XCTAssertEqual(DemoChallenge(server: server, me: me, now: at("2026-12-27T22:59:00Z"))?.currentWeek, 1)
        let second = try XCTUnwrap(DemoChallenge(server: server, me: me, now: at("2026-12-27T23:00:00Z")))
        XCTAssertEqual(second.currentWeek, 2)
        XCTAssertFalse(second.isUpcoming)
        XCTAssertFalse(second.canInvite)
    }

    func testRoundsThatAreOverOrNeverStartedAreNotShown() throws {
        for status in ["cancelled", "finished", "not_started"] {
            XCTAssertNil(DemoChallenge(server: try challenge(status: status), me: me))
        }
    }
}
