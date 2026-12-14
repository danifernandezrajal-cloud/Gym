#if DEBUG
import Foundation

/// A server in memory, so UI tests can walk the real sign-in, create and join flows.
/// The invite code FR2END22 exists. With -fake-running the person is signed in, in a challenge
/// that started this Monday.
final class FakeBackend: Backend {
    private let me = UUID()
    private var signedIn = false
    private var name = ""
    private var mine: [ServerChallenge] = []
    private var photos: [PhotoRef: Data] = [:]
    private var avatarPath: String?

    init(arguments: [String] = ProcessInfo.processInfo.arguments) {
        guard arguments.contains("-fake-running") else { return }
        signedIn = true
        name = "Dani"
        add(name: "Real Crew", target: 4, weeks: 8, stake: "Loser buys dinner", code: "FR2END22", others: ["Lucas"], running: true)
    }

    var currentUserID: UUID? { signedIn ? me : nil }
    func signInWithApple(idToken: String, nonce: String) async throws { signedIn = true }
    func signOut() async throws { signedIn = false }
    func profile() async throws -> ServerProfile { .init(displayName: name, avatarPath: avatarPath) }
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

    func checkIn(id: UUID, photo: Data, caption: String) async throws {
        photos[.init(bucket: .checkIns, path: "\(me.uuidString)/\(id.uuidString).jpg".lowercased())] = photo
        for c in mine.indices where mine[c].status == .active {
            for m in mine[c].members.indices where mine[c].members[m].userID == me {
                mine[c].members[m].visits.append(.init(day: Self.day(.now), week: 1,
                    checkIn: .init(id: id, checkedInAt: .now, caption: caption.isEmpty ? nil : caption)))
            }
        }
    }

    func setAvatar(_ photo: Data) async throws -> String {
        let path = "\(me.uuidString)/\(UUID().uuidString).jpg".lowercased()
        photos[.init(bucket: .avatars, path: path)] = photo
        avatarPath = path
        return path
    }

    func photo(_ ref: PhotoRef) async throws -> Data {
        guard let data = photos[ref] else { throw URLError(.fileDoesNotExist) }
        return data
    }

    func deleteAccount() async throws {
        signedIn = false
        name = ""
        mine = []
    }

    private func add(name: String, target: Int, weeks: Int, stake: String, code: String, others: [String], running: Bool = false) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let days = GymRules.daysUntilNextMonday(from: .now, calendar: calendar) - (running ? 7 : 0)
        let monday = calendar.date(byAdding: .day, value: days, to: .now)!
        mine.append(ServerChallenge(
            id: UUID(), name: name, weeklyTarget: target, durationWeeks: weeks, stake: stake,
            timezone: TimeZone.current.identifier,
            startsOn: Self.day(monday), code: code, status: running ? .active : .upcoming,
            members: others.map { .init(userID: UUID(), acceptedRulesAt: .now.addingTimeInterval(-60), profile: .init(displayName: $0), visits: []) }
                + [.init(userID: me, acceptedRulesAt: .now, profile: .init(displayName: self.name), visits: [])]))
    }

    private static func day(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
}
#endif
