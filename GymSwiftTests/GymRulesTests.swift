import XCTest
@testable import GymSwift

final class GymRulesTests: XCTestCase {
    func testChallengeDraftRequiresANameAndAllowedCommitment() {
        var draft = ChallengeDraft()
        XCTAssertEqual(draft.durationWeeks, 4)
        XCTAssertEqual(DemoChallenge.madrid.durationWeeks, 4)
        XCTAssertFalse(draft.isValid)
        draft.name = "Madrid Grind"
        XCTAssertFalse(draft.isValid)
        draft.stake = "Loser buys dinner"
        XCTAssertTrue(draft.isValid)
        draft.stake = "   "
        XCTAssertFalse(draft.isValid)
        draft.stake = "Loser buys dinner"
        draft.weeklyTarget = 7
        XCTAssertFalse(draft.isValid)
        draft.weeklyTarget = 4
        draft.durationWeeks = 5
        XCTAssertFalse(draft.isValid)
    }

    func testVerifiedCompletionIsCappedAndJokersNeverCreateVisits() {
        XCTAssertEqual(GymRules.completionPercent(verified: 11, target: 4, weeks: 3), 92)
        XCTAssertEqual(GymRules.completionPercent(verified: 40, target: 4, weeks: 3), 100)
        XCTAssertEqual(GymRules.completionPercent(verified: 0, target: 0, weeks: 3), 0)
        XCTAssertEqual(GymRules.completionPercent(verified: -1, target: 4, weeks: 3), 0)
    }

    func testLeaderboardUsesVerifiedVisits() {
        XCTAssertEqual(GymRules.ranked(DemoChallenge.madrid.members, target: 4, weeks: 3).map(\.name),
                       ["Willy", "Dani", "Lucas", "Santi"])
        XCTAssertEqual(GymRules.ranked(DemoChallenge.earlyBirds.members, target: 3, weeks: 2).map(\.name),
                       ["Dani", "Maria", "Alex"])
    }

    func testWeekBoundariesUseFixedChallengeTimezoneThroughDST() throws {
        let timezone = try XCTUnwrap(TimeZone(identifier: "America/New_York"))
        let formatter = ISO8601DateFormatter()
        let start = try XCTUnwrap(formatter.date(from: "2026-03-07T05:00:00Z"))
        let beforeBoundary = try XCTUnwrap(formatter.date(from: "2026-03-14T03:30:00Z"))
        let afterBoundary = try XCTUnwrap(formatter.date(from: "2026-03-14T04:30:00Z"))
        let beforeStart = try XCTUnwrap(formatter.date(from: "2026-03-06T03:30:00Z"))
        XCTAssertEqual(GymRules.weekIndex(start: start, instant: beforeBoundary, timezone: timezone, durationWeeks: 4), 0)
        XCTAssertEqual(GymRules.weekIndex(start: start, instant: afterBoundary, timezone: timezone, durationWeeks: 4), 1)
        XCTAssertNil(GymRules.weekIndex(start: start, instant: beforeStart, timezone: timezone, durationWeeks: 4))
    }
}
