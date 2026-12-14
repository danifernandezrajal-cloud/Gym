#if DEBUG
import Foundation

/// A server in memory, so UI tests can walk the real sign-in, create and join flows.
/// The invite code FR2END22 exists.
final class FakeBackend: Backend {
    private let me = UUID()
    private var signedIn = false
    private var name = ""
    private var mine: [ServerChallenge] = []

    var currentUserID: UUID? { signedIn ? me : nil }
    func signInWithApple(idToken: String, nonce: String) async throws { signedIn = true }
    func signOut() async throws { signedIn = false }
    func displayName() async throws -> String { name }
    func setDisplayName(_ name: String) async throws { self.name = name }
    func challenges() async throws -> [ServerChallenge] { mine }

    func createChallenge(_ draft: ChallengeDraft, timezone: String) async throws {
        add(name: draft.name, target: draft.weeklyTarget, weeks: draft.durationWeeks, stake: draft.stake,
            code: "NEWC2DE3", others: [])
    }

    func previewInvite(code: String) async throws -> InvitePreview? {
        guard code == "FR2END22" else { return nil }
        return InvitePreview(name: "Real Crew", inviterName: "Lucas", weeklyTarget: 4, durationWeeks: 8,
                             stake: "Loser buys dinner", status: .upcoming, isFull: false)
    }

    func joinChallenge(code: String) async throws -> Bool {
        guard code == "FR2END22" else { return false }
        add(name: "Real Crew", target: 4, weeks: 8, stake: "Loser buys dinner", code: code, others: ["Lucas"])
        return true
    }

    func deleteAccount() async throws {
        signedIn = false
        name = ""
        mine = []
    }

    private func add(name: String, target: Int, weeks: Int, stake: String, code: String, others: [String]) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let monday = calendar.date(byAdding: .day, value: GymRules.daysUntilNextMonday(from: .now, calendar: calendar), to: .now)!
        let day = calendar.dateComponents([.year, .month, .day], from: monday)
        mine.append(ServerChallenge(
            id: UUID(), name: name, weeklyTarget: target, durationWeeks: weeks, stake: stake,
            timezone: TimeZone.current.identifier,
            startsOn: String(format: "%04d-%02d-%02d", day.year!, day.month!, day.day!),
            code: code, status: .upcoming,
            members: others.map { .init(userID: UUID(), acceptedRulesAt: .now.addingTimeInterval(-60), profile: .init(displayName: $0)) }
                + [.init(userID: me, acceptedRulesAt: .now, profile: .init(displayName: self.name))]))
    }
}
#endif
