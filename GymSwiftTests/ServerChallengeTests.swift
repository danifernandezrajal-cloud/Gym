import Supabase
import XCTest
@testable import GymSwift

final class ServerChallengeTests: XCTestCase {
    private let me = UUID(uuidString: "11111111-1111-1111-1111-111111111111")!

    private func challenge(status: String, startsOn: String = "2026-12-21", timezone: String = "Europe/Madrid", myVisits: String = "", extra: String = "\"challenge_results\":null", goal: String = "4") throws -> ServerChallenge {
        let json = """
        {"id":"22222222-2222-2222-2222-222222222222","name":"Madrid Grind","weekly_target":\(goal),"duration_weeks":8,
         "stake":"Loser buys dinner","timezone":"\(timezone)","starts_on":"\(startsOn)","code":"ABCD2345","creator_id":"11111111-1111-1111-1111-111111111111","stake_kind":"forfeit","rematch_code":null,
         "challenge_messages":[{"id":"55555555-5555-5555-5555-555555555555","user_id":"11111111-1111-1111-1111-111111111111","body":"Hola","created_at":"2026-12-22T18:30:00+00:00"},
          {"id":"66666666-6666-6666-6666-666666666666","user_id":"77777777-7777-7777-7777-777777777777","body":"Adios","created_at":"2026-12-22T18:40:00+00:00"}],
         "check_in_reactions":[{"check_in_id":"44444444-4444-4444-4444-444444444441","user_id":"33333333-3333-3333-3333-333333333333","emoji":"🔥"},
          {"check_in_id":"44444444-4444-4444-4444-444444444441","user_id":"11111111-1111-1111-1111-111111111111","emoji":"🔥"}],
         \(extra),
         "challenge_status":"\(status)","challenge_members":[
          {"id":"a0000000-0000-0000-0000-000000000003","user_id":null,"accepted_rules_at":"2026-12-14T21:00:00.123456+00:00","profiles":null,
           "challenge_visits":[{"day":"2026-12-22","week":1,"check_ins":null}]},
          {"id":"a0000000-0000-0000-0000-000000000002","user_id":"33333333-3333-3333-3333-333333333333","accepted_rules_at":"2026-12-14T20:30:00+00:00","profiles":{"display_name":"","avatar_path":"a/b.jpg"},"challenge_visits":[]},
          {"id":"a0000000-0000-0000-0000-000000000001","user_id":"11111111-1111-1111-1111-111111111111","accepted_rules_at":"2026-12-14T20:00:00.5+00:00","profiles":{"display_name":"Dani","avatar_path":null},
           "challenge_visits":[\(myVisits)]}]}
        """
        return try PostgrestClient.Configuration.jsonDecoder.decode(ServerChallenge.self, from: Data(json.utf8))
    }

    private func at(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    func testAChallengeThatWentAwayIsToldOnce() throws {
        let friend = UUID()
        var cancelled = try challenge(status: "cancelled")
        XCTAssertEqual(GoneChallenge.find(in: [cancelled], me: me, seen: []), [], "whoever cancelled it knows")
        cancelled.creatorID = friend
        XCTAssertEqual(GoneChallenge.find(in: [cancelled], me: me, seen: []).map(\.title), ["\u{201C}Madrid Grind\u{201D} was cancelled"])
        XCTAssertEqual(GoneChallenge.find(in: [cancelled], me: me, seen: [cancelled.id.uuidString]), [], "only once")
        let expired = try challenge(status: "not_started")
        XCTAssertEqual(GoneChallenge.find(in: [expired], me: me, seen: []).map(\.expired), [true], "the creator is told too")
        for status in ["upcoming", "active", "finished"] {
            XCTAssertEqual(GoneChallenge.find(in: [try challenge(status: status)], me: me, seen: []), [])
        }
    }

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

    func testAnInviteSaysWhenItStarts() throws {
        let json = """
        {"name":"Crew","inviter_name":"Ana","weekly_target":4,"duration_weeks":4,"stake":"Dinner","stake_kind":"forfeit",
         "timezone":"Europe/Madrid","starts_on":"2027-01-05","status":"upcoming","is_full":false}
        """
        let invite = try JSONDecoder().decode(InvitePreview.self, from: Data(json.utf8))
        let format = ISO8601DateFormatter()
        XCTAssertEqual(invite.startLabel(now: format.date(from: "2027-01-02T12:00:00Z")!), "Starts in 3 days")
        // Already the 4th in Madrid.
        XCTAssertEqual(invite.startLabel(now: format.date(from: "2027-01-03T23:30:00Z")!), "Starts tomorrow")
        // Its day came with nobody else in: it waits for the first friend.
        XCTAssertEqual(invite.startLabel(now: format.date(from: "2027-01-09T12:00:00Z")!), "Starts when you join")
    }

    func testChatMixesMessagesAndCheckInsWithReactions() throws {
        let visit = #"{"day":"2026-12-22","week":1,"check_ins":{"id":"44444444-4444-4444-4444-444444444441","checked_in_at":"2026-12-22T18:35:00+00:00","caption":null}}"#
        let shown = try XCTUnwrap(DemoChallenge(server: try challenge(status: "active", myVisits: visit), me: me, now: at("2026-12-22T20:00:00Z")))
        let last = shown.chat.suffix(3)
        XCTAssertEqual(last.map(\.isMine), [true, false, false])
        guard case let .checkIn(_, _, _, reactions) = Array(last)[1].kind else { return XCTFail("The check-in goes between both messages") }
        XCTAssertEqual(reactions.map(\.count), [2])
        XCTAssertTrue(reactions[0].mine)
        // The author is no longer in the crew.
        guard case let .message(person, text) = Array(last)[2].kind else { return XCTFail("The last one is a message") }
        XCTAssertEqual([person, text], ["Former member", "Adios"])
    }

    func testAFinishedRoundShowsTheServersResultForAMonth() throws {
        let results = """
        "challenge_results":[{"member_id":"a0000000-0000-0000-0000-000000000001","visits":20,"won":true,"pays":false},
         {"member_id":"a0000000-0000-0000-0000-000000000002","visits":9,"won":false,"pays":true}]
        """
        let server = try challenge(status: "finished", extra: results)
        let shown = try XCTUnwrap(DemoChallenge(server: server, me: me, now: at("2027-02-15T10:00:00Z")))
        let result = try XCTUnwrap(shown.result)
        XCTAssertEqual(result.headline, "You win.")
        XCTAssertEqual(result.goal, 32)
        XCTAssertEqual(result.rows.map(\.pays), [false, true])
        XCTAssertFalse(shown.canInvite)
        XCTAssertTrue(shown.createdByMe)
        XCTAssertNil(DemoChallenge(server: server, me: me, now: at("2027-04-15T10:00:00Z")))
    }

    func testNotificationChoicesReachTheServerWithQuietHoursOffAsAnEmptyRange() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "notification-tests"))
        defaults.removePersistentDomain(forName: "notification-tests")
        let madrid = try XCTUnwrap(TimeZone(identifier: "Europe/Madrid"))
        XCTAssertEqual(NotificationPrefs.saved(defaults: defaults, timezone: madrid).p_quiet_to, 480)
        defaults.set(false, forKey: NotificationPrefs.quietKey)
        defaults.set(false, forKey: "notify_chat")
        let saved = NotificationPrefs.saved(defaults: defaults, timezone: madrid)
        XCTAssertEqual(saved.p_quiet_from, saved.p_quiet_to)
        XCTAssertFalse(saved.p_chat)
        XCTAssertTrue(saved.p_friends)
        XCTAssertEqual(saved.p_timezone, "Europe/Madrid")
    }

    func testLastPlaceIsSharedAndNobodyIsLastWhenLevel() {
        func member(_ id: String, _ total: Int) -> DemoMember { .init(id: id, name: id, weekCount: 0, verifiedTotal: total) }
        XCTAssertTrue(GymRules.inDanger([]).isEmpty)
        XCTAssertTrue(GymRules.inDanger([member("a", 3), member("b", 3)]).isEmpty)
        XCTAssertEqual(GymRules.inDanger([member("a", 3), member("b", 1), member("c", 1)]).map(\.id), ["b", "c"])
    }

    func testPhotosAreShrunkBeforeSending() throws {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(size: CGSize(width: 1500, height: 2000), format: format).image { $0.fill(CGRect(x: 0, y: 0, width: 1500, height: 2000)) }
        let sent = try XCTUnwrap(image.jpeg(maxPixels: 1600).flatMap { UIImage(data: $0) })
        XCTAssertEqual(sent.size, CGSize(width: 1200, height: 1600))
    }

    func testAChallengeWhoseDayCameAloneWaitsForAFriend() throws {
        let server = try challenge(status: "upcoming", startsOn: "2026-12-21")
        let shown = try XCTUnwrap(DemoChallenge(server: server, me: me, now: at("2026-12-22T10:00:00Z")))
        XCTAssertTrue(shown.waitingForFriend)
        XCTAssertTrue(shown.isUpcoming)
        XCTAssertEqual(shown.startsIn, 0)
        XCTAssertEqual(shown.startLabel, "Starts when a friend joins")
        XCTAssertTrue(shown.canStartNow)
    }

    func testWeeksRunSevenDaysFromAnyStartDay() throws {
        // Starts on Wednesday the 23rd; Friday the 25th is its third day.
        let server = try challenge(status: "active", startsOn: "2026-12-23")
        let shown = try XCTUnwrap(DemoChallenge(server: server, me: me, now: at("2026-12-25T10:00:00Z")))
        XCTAssertEqual(shown.firstWeekday, 2)
        XCTAssertEqual(shown.dayInWeek, 2)
        XCTAssertEqual(shown.currentWeek, 1)
        let later = try XCTUnwrap(DemoChallenge(server: server, me: me, now: at("2026-12-30T10:00:00Z")))
        XCTAssertEqual(later.currentWeek, 2)
        XCTAssertEqual(later.dayInWeek, 0)
    }

    func testRoundsThatAreOverOrNeverStartedAreNotShown() throws {
        for status in ["cancelled", "not_started"] {
            XCTAssertNil(DemoChallenge(server: try challenge(status: status), me: me))
        }
    }

    func testAChallengeWithNoWeeklyGoalCountsEveryVisit() throws {
        let server = try challenge(status: "active", startsOn: "2026-12-14",
                                   myVisits: (14...19).map { "{\"day\":\"2026-12-\($0)\",\"week\":1,\"check_ins\":null}" }.joined(separator: ","),
                                   goal: "null")
        XCTAssertNil(server.weeklyGoal)
        XCTAssertEqual(server.weeklyTarget, GymRules.noGoal)
        let challenge = try XCTUnwrap(DemoChallenge(server: server, me: me, now: at("2026-12-22T12:00:00Z")))
        XCTAssertFalse(challenge.hasGoal)
        // Six visits in a week all count: nothing caps them at a goal.
        XCTAssertEqual(challenge.me?.verifiedTotal, 6)
    }
}
