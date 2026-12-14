import Supabase
import XCTest
@testable import GymSwift

final class ServerChallengeTests: XCTestCase {
    private let me = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!

    private func challenge(status: String, startsOn: String = "2026-12-21", timezone: String = "Europe/Madrid", myVisits: String = "") throws -> ServerChallenge {
        let json = """
        {"id":"22222222-2222-2222-2222-222222222222","name":"Madrid Grind","weekly_target":4,"duration_weeks":8,
         "stake":"Loser buys dinner","timezone":"\(timezone)","starts_on":"\(startsOn)","code":"ABCD2345",
         "challenge_status":"\(status)","challenge_members":[
          {"user_id":null,"accepted_rules_at":"2026-12-14T21:00:00.123456+00:00","profiles":null,
           "challenge_visits":[{"day":"2026-12-22","week":1,"check_ins":null}]},
          {"user_id":"33333333-3333-3333-3333-333333333333","accepted_rules_at":"2026-12-14T20:30:00+00:00","profiles":{"display_name":"","avatar_path":"a/b.jpg"},"challenge_visits":[]},
          {"user_id":"11111111-1111-1111-1111-111111111111","accepted_rules_at":"2026-12-14T20:00:00.5+00:00","profiles":{"display_name":"Dani","avatar_path":null},
           "challenge_visits":[\(myVisits)]}]}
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

    func testVisitsCountPerWeekAndExtraOnesDontCarryOver() throws {
        let visits = (1...5).map { n in
            """
            {"day":"2026-12-2\(n)","week":1,"check_ins":{"id":"44444444-4444-4444-4444-44444444444\(n)",
             "checked_in_at":"2026-12-2\(n)T18:00:00+00:00","caption":\(n == 5 ? "\"Made it\"" : "null")}}
            """
        } + [#"{"day":"2026-12-29","week":2,"check_ins":{"id":"44444444-4444-4444-4444-444444444449","checked_in_at":"2026-12-28T23:30:00+00:00","caption":null}}"#]
        let server = try challenge(status: "active", myVisits: visits.joined(separator: ","))
        // Already Tuesday the 29th in Madrid.
        let shown = try XCTUnwrap(DemoChallenge(server: server, me: me, now: at("2026-12-28T23:45:00Z")))
        let dani = try XCTUnwrap(shown.me)
        XCTAssertEqual(dani.history, [5, 1])
        XCTAssertEqual(dani.weekCount, 1)
        XCTAssertEqual(dani.verifiedTotal, 5)
        XCTAssertTrue(dani.wentToday)
        XCTAssertEqual(shown.myWeekdays, [1])

        // Someone who deleted their account keeps the visit, without a photo in the chat.
        XCTAssertEqual(shown.members.last?.verifiedTotal, 1)
        XCTAssertEqual(shown.members[1].avatarPath, "a/b.jpg")
        let photos = shown.chat.compactMap(\.photo)
        XCTAssertEqual(photos.count, 6)
        XCTAssertEqual(photos.last, PhotoRef(bucket: .checkIns,
            path: "11111111-1111-1111-1111-111111111111/44444444-4444-4444-4444-444444444449.jpg"))
        XCTAssertEqual(shown.posts.map(\.visit), ["1/4"])
        XCTAssertFalse(try XCTUnwrap(DemoChallenge(server: server, me: me, now: at("2026-12-29T23:30:00Z"))?.me).wentToday)
    }

    func testPhotosAreShrunkBeforeSending() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1500, height: 2000), format: format).image { $0.fill(CGRect(x: 0, y: 0, width: 1500, height: 2000)) }
        let sent = try XCTUnwrap(image.jpeg(maxPixels: 1600).flatMap { UIImage(data: $0) })
        XCTAssertEqual(sent.size, CGSize(width: 1200, height: 1600))
    }

    func testRoundsThatAreOverOrNeverStartedAreNotShown() throws {
        for status in ["cancelled", "finished", "not_started"] {
            XCTAssertNil(DemoChallenge(server: try challenge(status: status), me: me))
        }
    }
}
