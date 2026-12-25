import UserNotifications
import XCTest
@testable import GymSwift

final class InviteLinkTests: XCTestCase {
    func testTheSharedLinkOpensTheSameInvite() throws {
        let link = try XCTUnwrap(InviteLink(code: "FR2END22"))
        XCTAssertEqual(link.url.absoluteString, "https://allingym.github.io/join/#FR2END22")
        XCTAssertEqual(InviteLink(url: link.url), link)
        XCTAssertEqual(InviteLink(url: URL(string: "https://allingym.github.io/join#fr2end22")!), link)
    }

    func testOtherLinksAreIgnored() {
        for text in ["https://allingym.github.io/join/", "https://allingym.github.io/join/#FR2",
                     "https://allingym.github.io/join/#FR2-ND22", "https://allingym.github.io/#FR2END22",
                     "https://example.com/join/#FR2END22", "http://allingym.github.io/join/#FR2END22"] {
            XCTAssertNil(InviteLink(url: URL(string: text)!), text)
        }
    }
}

final class PushTests: XCTestCase {
    func testTheRunningAppDecidesWhatShowsWhileOpen() {
        XCTAssertTrue(UNUserNotificationCenter.current().delegate is PushDelegate)
    }

    func testNotificationsShowWhileTheAppIsOpenExceptTheChatBeingRead() {
        XCTAssertTrue(PushDelegate.presentation(kind: "nudges", challenge: "ab", openChat: nil).contains(.banner))
        XCTAssertTrue(PushDelegate.presentation(kind: "nudges", challenge: "ab", openChat: "AB").contains(.banner))
        XCTAssertTrue(PushDelegate.presentation(kind: "chat", challenge: "ab", openChat: "cd").contains(.banner))
        XCTAssertEqual(PushDelegate.presentation(kind: "chat", challenge: "ab", openChat: "AB"), [])
    }
}

final class GymRulesTests: XCTestCase {
    func testTiesShareThePlaceAndNobodyLeadsWhenAllAreLevel() {
        func member(_ id: String, _ visits: Int) -> DemoMember {
            DemoMember(id: id, name: id, weekCount: visits, verifiedTotal: visits)
        }
        let level = [member("a", 1), member("b", 1)]
        XCTAssertEqual(level.map { GymRules.place(of: $0, in: level) }, [1, 1])
        XCTAssertTrue(GymRules.leading(level).isEmpty)

        let race = [member("a", 3), member("b", 3), member("c", 1)]
        XCTAssertEqual(race.map { GymRules.place(of: $0, in: race) }, [1, 1, 3])
        XCTAssertEqual(GymRules.leading(race).map(\.id), ["a", "b"])
    }

    func testTheStakeReadsAsTheServerWritesIt() {
        XCTAssertEqual(Stake(winner: " Picks the plan ", loser: "Buys everyone dinner").text,
                       "Winner: Picks the plan · Last place: Buys everyone dinner")
        XCTAssertEqual(Stake(winner: "Picks the plan", loser: " ").text, "Winner: Picks the plan")
        XCTAssertTrue(Stake(winner: " ", loser: "\n").isEmpty)
    }

    func testChallengeDraftRequiresANameAndAllowedCommitment() {
        var draft = ChallengeDraft()
        XCTAssertEqual(draft.durationWeeks, 4)
        XCTAssertEqual(DemoChallenge.madrid.durationWeeks, 4)
        XCTAssertFalse(draft.isValid)
        draft.name = "Madrid Grind"
        XCTAssertFalse(draft.isValid)
        draft.stake.loser = "Buys everyone dinner"
        XCTAssertTrue(draft.isValid)
        draft.stake.loser = "   "
        XCTAssertFalse(draft.isValid)
        draft.stake.loser = "Buys everyone dinner"
        draft.weeklyTarget = 2
        XCTAssertFalse(draft.isValid)
        draft.weeklyTarget = 8
        XCTAssertFalse(draft.isValid)
        // No weekly goal: whoever goes most wins.
        draft.weeklyTarget = GymRules.noGoal
        XCTAssertTrue(draft.isValid)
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

    func testRoundVerdictPutsTheWinnerFirstAndWhoPaysLast() {
        let table = GymRules.finalStandings(Array(DemoMonthlyRound.october.standings.reversed()))
        XCTAssertEqual(table.first?.name, DemoMonthlyRound.october.winner)
        XCTAssertEqual(table.last?.name, "Santi")
        let tied = GymRules.finalStandings([.init(id: "b", name: "B", visits: 5), .init(id: "a", name: "A", visits: 5)])
        XCTAssertEqual(tied.map(\.id), ["a", "b"])
    }

    func testOneCheckInCompletesOrKeepsEachWeekWithoutOvercounting() {
        let outcome = GymRules.checkInOutcome(DemoChallenge.sampleActive)
        XCTAssertEqual(outcome.map(\.id), ["madrid", "early-birds"])
        XCTAssertEqual(outcome[0].before, 3)
        XCTAssertEqual(outcome[0].after, 4)
        XCTAssertTrue(outcome[0].completesWeek)
        XCTAssertEqual(outcome[1].after, 3)
        XCTAssertTrue(outcome[1].wasAlreadyDone)
        XCTAssertFalse(outcome[1].completesWeek)
    }

    func testInviteCodesAreShortReadableAndStable() {
        XCTAssertEqual(GymRules.inviteCode(for: "Madrid Grind"), "MADRID55")
        XCTAssertEqual(GymRules.inviteCode(for: "Madrid Grind"), GymRules.inviteCode(for: "Madrid Grind"))
        XCTAssertTrue(GymRules.inviteCode(for: "123").hasPrefix("CREW"))
        XCTAssertTrue(GymRules.inviteCode(for: "Éclair crew 💪").allSatisfy { $0.isASCII && ($0.isUppercase || $0.isNumber) })
    }

    func testUpcomingChallengesSayWhenTheyStartAndDontCountVisitsYet() {
        XCTAssertEqual(GymRules.startLabel(daysUntilStart: 0), "Started")
        XCTAssertEqual(GymRules.startLabel(daysUntilStart: 1), "Starts tomorrow")
        XCTAssertEqual(GymRules.startLabel(daysUntilStart: 4), "Starts in 4 days")
        XCTAssertTrue(DemoChallenge.sampleUpcoming.allSatisfy(\.isUpcoming))
        XCTAssertFalse(DemoChallenge.sampleActive.contains(where: \.isUpcoming))
        XCTAssertEqual(GymRules.checkInOutcome(DemoChallenge.sampleActive).map(\.id), ["madrid", "early-birds"])
    }

    func testTeamWeeksAddUpTheCrewAndCapEachPerson() {
        XCTAssertEqual(GymRules.teamWeeks(.madrid), [
            TeamWeek(id: 1, done: 15, target: 16),
            TeamWeek(id: 2, done: 14, target: 16),
            TeamWeek(id: 3, done: 10, target: 16)
        ])
        XCTAssertTrue(GymRules.teamWeeks(.morningCrew).isEmpty)
    }

    func testQuietHoursCanRunPastMidnight() {
        XCTAssertTrue(GymRules.isQuiet(minute: 23 * 60 + 30, from: 23 * 60, to: 8 * 60))
        XCTAssertTrue(GymRules.isQuiet(minute: 7 * 60, from: 23 * 60, to: 8 * 60))
        XCTAssertFalse(GymRules.isQuiet(minute: 8 * 60, from: 23 * 60, to: 8 * 60))
        XCTAssertFalse(GymRules.isQuiet(minute: 12 * 60, from: 23 * 60, to: 8 * 60))
        XCTAssertTrue(GymRules.isQuiet(minute: 14 * 60, from: 13 * 60, to: 15 * 60))
        XCTAssertFalse(GymRules.isQuiet(minute: 14 * 60, from: 9 * 60, to: 9 * 60))
        XCTAssertEqual(GymRules.clock(23 * 60), "23:00")
        XCTAssertEqual(GymRules.clock(8 * 60 + 5), "08:05")
    }

    func testANewChallengeStartsOnTheNextMonday() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let monday = DateComponents(calendar: calendar, year: 2026, month: 12, day: 14, hour: 12).date!
        let sunday = DateComponents(calendar: calendar, year: 2026, month: 12, day: 20, hour: 12).date!
        let wednesday = DateComponents(calendar: calendar, year: 2026, month: 12, day: 16, hour: 12).date!
        XCTAssertEqual(GymRules.daysUntilNextMonday(from: monday, calendar: calendar), 7)
        XCTAssertEqual(GymRules.daysUntilNextMonday(from: sunday, calendar: calendar), 1)
        XCTAssertEqual(GymRules.daysUntilNextMonday(from: wednesday, calendar: calendar), 5)
    }

    func testALocalChallengeIsJustYouWaitingForFriends() {
        var draft = ChallengeDraft()
        draft.name = "  Morning Crew "
        draft.weeklyTarget = 3
        draft.durationWeeks = 6
        draft.stake.loser = " Buys the coffees "
        let defaults = UserDefaults(suiteName: "local-challenge-test")!
        defaults.removePersistentDomain(forName: "local-challenge-test")
        LocalChallenge(draft: draft).save(to: defaults)
        let challenge = LocalChallenge.load(from: defaults)!.challenge(me: "Dani")
        XCTAssertEqual(challenge.name, "Morning Crew")
        XCTAssertEqual(challenge.stake, "Last place: Buys the coffees")
        XCTAssertTrue(challenge.isUpcoming)
        XCTAssertEqual(challenge.members.map(\.isMe), [true])
        XCTAssertEqual(challenge.openSeats, 3)
        LocalChallenge.remove(from: defaults)
        XCTAssertNil(LocalChallenge.load(from: defaults))
    }

    func testRemainingVisitsNeverGoNegative() {
        XCTAssertEqual(GymRules.remaining(weekCount: 3, target: 4), 1)
        XCTAssertEqual(GymRules.remaining(weekCount: 5, target: 4), 0)
        XCTAssertEqual(GymRules.remaining(weekCount: -2, target: 3), 3)
    }

    func testOneVisitCountsInEveryChallengeAndTheMostUrgentIsShownFirst() {
        // The signed-in person has the same visits this week in both sample challenges.
        XCTAssertEqual(DemoChallenge.madrid.me?.weekCount, DemoChallenge.earlyBirds.me?.weekCount)
        XCTAssertEqual(GymRules.mostUrgent(DemoChallenge.sampleActive)?.id, "madrid")
        XCTAssertNil(GymRules.mostUrgent([.earlyBirds]))
    }

    func testFriendsAcrossChallengesAreListedOnceWithoutMe() {
        let friends = GymRules.friends(in: DemoChallenge.sampleActive + [DemoChallenge.madrid])
        XCTAssertEqual(friends.map(\.id), ["willy", "lucas", "santi", "maria", "alex"])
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
    func testDeletingTheAccountErasesEverythingStoredOnThisIPhone() {
        let defaults = UserDefaults(suiteName: "delete-account-test")!
        defaults.set("Dani", forKey: LocalAccount.nameKey)
        defaults.set(false, forKey: NotificationPrefs.quietKey)
        defaults.set(false, forKey: "notify_nudges")
        LocalChallenge(draft: ChallengeDraft()).save(to: defaults)

        LocalAccount.erase(defaults: defaults)

        XCTAssertNil(defaults.string(forKey: LocalAccount.nameKey))
        XCTAssertNil(defaults.object(forKey: NotificationPrefs.quietKey))
        XCTAssertNil(defaults.object(forKey: "notify_nudges"))
        XCTAssertNil(LocalChallenge.load(from: defaults))
    }

    func testWithoutAWeeklyGoalEveryVisitCountsAndNoWeekIsEverDone() {
        XCTAssertFalse(GymRules.hasGoal(GymRules.noGoal))
        XCTAssertTrue(GymRules.hasGoal(3))
        XCTAssertEqual(GymRules.goalText(GymRules.noGoal), "Most visits wins")
        XCTAssertEqual(GymRules.perWeek(4), "4 per week")

        let free = DemoChallenge(id: "free", name: "Free", currentWeek: 2, durationWeeks: 4,
                                 weeklyTarget: GymRules.noGoal, stake: "Dinner",
                                 members: [.init(id: DemoChallenge.meID, name: "Dani", weekCount: 6, verifiedTotal: 11)],
                                 posts: [])
        XCTAssertFalse(free.hasGoal)
        // A sixth visit this week still counts, and there is no week to complete.
        let outcome = GymRules.checkInOutcome([free])[0]
        XCTAssertEqual(outcome.after, 7)
        XCTAssertFalse(outcome.completesWeek)
        XCTAssertFalse(outcome.wasAlreadyDone)
        // Nothing is "missing" without a goal, so it never comes first as the most urgent.
        XCTAssertNil(GymRules.mostUrgent([free]))
        XCTAssertEqual(GymRules.mostUrgent([free, .madrid])?.id, DemoChallenge.madrid.id)
    }

    func testAPersonsStatsCoverEveryWeekSoFar() {
        let santi = DemoMember(id: "santi", name: "Santi", weekCount: 2, verifiedTotal: 9, history: [4, 3, 2])
        let stats = GymRules.memberStats(santi, target: 4, currentWeek: 3)
        XCTAssertEqual(stats.weeks, [4, 3, 2])
        XCTAssertEqual(stats.total, 9)
        XCTAssertEqual(stats.bestWeek, 4)
        // Only the first week reached the goal; the current one hasn't yet.
        XCTAssertEqual(stats.weeksOnGoal, 1)

        // A week with no visits still shows, as zero.
        let late = DemoMember(id: "late", name: "Late", weekCount: 0, verifiedTotal: 1, history: [1])
        XCTAssertEqual(GymRules.memberStats(late, target: 3, currentWeek: 2).weeks, [1, 0])

        // Without a goal there are no weeks "on goal".
        XCTAssertNil(GymRules.memberStats(santi, target: GymRules.noGoal, currentWeek: 3).weeksOnGoal)
        // Before the first week, nothing to show.
        XCTAssertEqual(GymRules.memberStats(santi, target: 4, currentWeek: 0).weeks, [])
    }
}
