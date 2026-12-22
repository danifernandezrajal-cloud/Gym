#if DEBUG
import Foundation

/// A server in memory, so UI tests can walk the real sign-in, create and join flows.
/// The invite code FR2END22 exists. With -fake-running the person is signed in, in a challenge
/// that started this Monday; with -fake-finished, in one that just ended. -fake-cancelled adds
/// one that Lucas called off.
final class FakeBackend: Backend {
    private let me = UUID()
    private var signedIn = false
    private var name = ""
    private var mine: [ServerChallenge] = []
    private var photos: [PhotoRef: Data] = [:]
    private var avatarPath: String?

    init(arguments: [String] = ProcessInfo.processInfo.arguments) {
        let finished = arguments.contains("-fake-finished")
        guard finished || arguments.contains("-fake-running") else { return }
        signedIn = true
        name = "Dani"
        add(name: "Real Crew", target: 4, weeks: 8, stake: "Winner: Picks the plan · Last place: Buys everyone dinner",
            code: "FR2END22", others: ["Lucas"], running: true)
        if arguments.contains("-fake-cancelled") {
            // A new one each launch, so the notice shows every time.
            mine.append(ServerChallenge(id: UUID(), name: "Beach Crew", weeklyGoal: 3, durationWeeks: 4, stake: "Coffee",
                timezone: TimeZone.current.identifier, startsOn: Self.day(.now), code: "BEACH234", status: .cancelled,
                creatorID: UUID(), members: []))
        }
        if finished {
            mine[0] = ServerChallenge(id: mine[0].id, name: "Real Crew", weeklyGoal: 4, durationWeeks: 4,
                stake: "Winner: Picks the plan · Last place: Buys everyone dinner",
                timezone: TimeZone.current.identifier, startsOn: Self.day(.now.addingTimeInterval(-29 * 86_400)),
                code: "FR2END22", status: .finished, winnerStake: "Picks the plan", loserStake: "Buys everyone dinner", members: mine[0].members,
                results: [.init(memberID: mine[0].members[1].id, visits: 15, won: true, pays: false),
                          .init(memberID: mine[0].members[0].id, visits: 9, won: false, pays: true)])
        }
    }

    var currentUserID: UUID? { signedIn ? me : nil }
    func signInWithApple(idToken: String, nonce: String) async throws { signedIn = true }
    func signInAnonymously() async throws { signedIn = true }
    func signOut() async throws { signedIn = false }
    func profile() async throws -> ServerProfile { .init(displayName: name, avatarPath: avatarPath) }
    func setDisplayName(_ name: String) async throws { self.name = name }
    func challenges() async throws -> [ServerChallenge] { mine }

    func createChallenge(_ draft: ChallengeDraft, timezone: String) async throws {
        // Like a real connection, so a second tap has time to land.
        try await Task.sleep(for: .seconds(1))
        add(name: draft.name, target: draft.weeklyTarget, weeks: draft.durationWeeks, stake: draft.stake.text,
            code: "NEWC2DE3", others: [], createdByMe: true, startsOn: draft.startDay)
    }

    func startChallengeNow(_ id: UUID) async throws {
        guard let c = mine.firstIndex(where: { $0.id == id }), mine[c].members.count >= 2 else { return }
        let old = mine[c]
        mine[c] = ServerChallenge(id: old.id, name: old.name, weeklyGoal: old.weeklyGoal, durationWeeks: old.durationWeeks,
            stake: old.stake, timezone: old.timezone, startsOn: Self.day(.now), code: old.code, status: .active,
            creatorID: old.creatorID, members: old.members, messages: old.messages, reactions: old.reactions,
            photoPath: old.photoPath)
    }

    func previewInvite(code: String) async throws -> InvitePreview? {
        guard code == "FR2END22" else { return nil }
        return InvitePreview(name: "Real Crew", inviterName: "Lucas", weeklyGoal: 4, durationWeeks: 8,
                             stake: "Loser buys dinner", status: .upcoming, isFull: false,
                             startsOn: Self.day(.now.addingTimeInterval(86_400)), timezone: TimeZone.current.identifier)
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

    func setChallengePhoto(_ photo: Data?, for challenge: UUID) async throws {
        guard let c = mine.firstIndex(where: { $0.id == challenge }) else { return }
        guard mine[c].creatorID == me else { throw URLError(.noPermissionsToReadFile) }
        if let photo {
            let path = "\(challenge.uuidString)/\(UUID().uuidString).jpg".lowercased()
            photos[.init(bucket: .challengePhotos, path: path)] = photo
            mine[c].photoPath = path
        } else {
            mine[c].photoPath = nil
        }
    }

    func photo(_ ref: PhotoRef) async throws -> Data {
        guard let data = photos[ref] else { throw URLError(.fileDoesNotExist) }
        return data
    }

    func sendMessage(id: UUID, _ text: String, to challenge: UUID) async throws {
        guard let c = mine.firstIndex(where: { $0.id == challenge }) else { return }
        mine[c].messages.append(.init(id: id, userID: me, body: text, createdAt: .now))
    }

    func react(_ emoji: String, to checkIn: UUID, in challenge: UUID, on: Bool) async throws {
        guard let c = mine.firstIndex(where: { $0.id == challenge }) else { return }
        mine[c].reactions.removeAll { $0.checkInID == checkIn && $0.userID == me }
        if on { mine[c].reactions.append(.init(checkInID: checkIn, userID: me, emoji: emoji)) }
    }

    var sendsNotifications: Bool { false }
    func registerPushToken(_ token: String, sandbox: Bool) async throws {}
    func removePushToken(_ token: String) async throws {}
    func saveNotificationSettings(_ settings: NotificationPrefs.Saved) async throws {}
    func nudge(_ person: UUID, in challenge: UUID, line: NudgeLine) async throws {}

    private var blockedPeople: Set<UUID> = []
    func report(_ kind: ReportKind, _ target: UUID, reason: ReportReason) async throws {}
    func blocked() async throws -> [UUID] { Array(blockedPeople) }
    func block(_ person: UUID) async throws { blockedPeople.insert(person) }
    func unblock(_ person: UUID) async throws { blockedPeople.remove(person) }

    func leaveChallenge(_ id: UUID) async throws { mine.removeAll { $0.id == id } }
    func cancelChallenge(_ id: UUID) async throws { mine.removeAll { $0.id == id } }

    func createRematch(of id: UUID, stake: Stake) async throws {
        guard let c = mine.firstIndex(where: { $0.id == id }) else { return }
        mine[c].rematchCode = "REMATCH2"
        // Like the server: same rules, starting today, waiting for a friend.
        add(name: mine[c].name, target: mine[c].weeklyTarget, weeks: mine[c].durationWeeks, stake: stake.text,
            code: "REMATCH2", others: [], createdByMe: true, startsOn: .now)
    }

    var usesApple: Bool { false }
    func revokeApple(authorizationCode: String) async throws {}

    func deleteAccount() async throws {
        signedIn = false
        name = ""
        mine = []
    }

    private func add(name: String, target: Int, weeks: Int, stake: String, code: String, others: [String],
                     running: Bool = false, createdByMe: Bool = false, startsOn: Date? = nil) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let days = GymRules.daysUntilNextMonday(from: .now, calendar: calendar) - (running ? 7 : 0)
        let start = startsOn ?? calendar.date(byAdding: .day, value: days, to: .now)!
        mine.append(ServerChallenge(
            id: UUID(), name: name, weeklyGoal: GymRules.hasGoal(target) ? target : nil, durationWeeks: weeks, stake: stake,
            timezone: TimeZone.current.identifier,
            startsOn: Self.day(start), code: code, status: running ? .active : .upcoming,
            creatorID: createdByMe ? me : nil,
            members: others.map { .init(id: UUID(), userID: UUID(), acceptedRulesAt: .now.addingTimeInterval(-60), profile: .init(displayName: $0), visits: []) }
                + [.init(id: UUID(), userID: me, acceptedRulesAt: .now, profile: .init(displayName: self.name), visits: [])]))
    }

    private static func day(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }
}
#endif
