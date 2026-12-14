import AuthenticationServices
import CryptoKit
import SwiftUI

/// The signed-in person and their challenges. Without a backend the app shows example data.
@MainActor
final class Account: ObservableObject {
    enum Phase { case loading, failed, signedOut, signedIn }

    @Published private(set) var phase: Phase
    @Published private(set) var name = ""
    /// True once the person is done with onboarding: they have a name and a challenge.
    @Published private(set) var isInside = false
    /// Changes when the challenges on screen are out of date.
    @Published private(set) var revision = 0

    private let backend: Backend?
    private var shown: [DemoChallenge] = []

    var isLive: Bool { backend != nil }
    var hasChallenges: Bool { !shown.isEmpty }
    /// False while `name` is only a suggestion from Apple.
    private(set) var hasSavedName = false
    /// The challenge just created, for the invite step.
    private(set) var created: DemoChallenge?

    init(backend: Backend?) {
        self.backend = backend
        phase = backend?.currentUserID == nil ? .signedOut : .loading
        DemoChallenge.live = backend == nil ? nil : []
    }

    /// Example data for UI tests and for builds without a Supabase project.
    static func forLaunch(arguments: [String] = ProcessInfo.processInfo.arguments) -> Account {
        #if DEBUG
        if arguments.contains("-fake-backend") { return Account(backend: FakeBackend()) }
        #endif
        if arguments.contains("-reset-demo-for-ui-tests") { return Account(backend: nil) }
        return Account(backend: SupabaseBackend())
    }

    /// Loads the person's data on launch, and again when the app comes back to the front.
    func refresh() async {
        guard let backend, backend.currentUserID != nil, phase != .signedOut else { return }
        do {
            try await load()
            if phase != .signedIn {
                hasSavedName = !name.isEmpty
                isInside = hasSavedName && !shown.isEmpty
                phase = .signedIn
            } else if isInside, shown.isEmpty {
                isInside = false
            }
        } catch {
            if backend.currentUserID == nil {
                clear()
            } else if phase != .signedIn {
                phase = .failed
            }
        }
    }

    func retry() async {
        phase = .loading
        await refresh()
    }

    func signIn(idToken: String, nonce: String, appleName: String) async throws {
        guard let backend else { return }
        try await backend.signInWithApple(idToken: idToken, nonce: nonce)
        try await load()
        hasSavedName = !name.isEmpty
        // Apple gives the name only the first time, and only to the app.
        if name.isEmpty { name = appleName }
        phase = .signedIn
    }

    func setName(_ newName: String) async throws {
        try await backend?.setDisplayName(newName)
        keepName(newName)
        hasSavedName = true
    }

    func create(_ draft: ChallengeDraft) async throws {
        guard let backend else { return }
        let before = Set(shown.map(\.id))
        try await backend.createChallenge(draft, timezone: TimeZone.current.identifier)
        try await load()
        created = shown.first { !before.contains($0.id) }
    }

    func preview(code: String) async throws -> InvitePreview? {
        try await backend?.previewInvite(code: code)
    }

    func join(code: String) async throws -> Bool {
        guard let backend, try await backend.joinChallenge(code: code) else { return false }
        try await load()
        return true
    }

    func enter() { isInside = true }

    func signOut() async {
        try? await backend?.signOut()
        clear()
    }

    func deleteAccount() async throws {
        try await backend?.deleteAccount()
        clear()
    }

    private func load() async throws {
        guard let backend, let me = backend.currentUserID else { return }
        async let loadedName = backend.displayName()
        async let loaded = backend.challenges()
        keepName(try await loadedName)
        let challenges = try await loaded.compactMap { DemoChallenge(server: $0, me: me) }
        if challenges != shown {
            shown = challenges
            DemoChallenge.live = challenges
            revision += 1
        }
    }

    private func keepName(_ newName: String) {
        name = newName
        UserDefaults.standard.set(newName, forKey: LocalAccount.nameKey)
    }

    private func clear() {
        LocalAccount.erase()
        name = ""
        hasSavedName = false
        shown = []
        created = nil
        DemoChallenge.live = []
        isInside = false
        phase = .signedOut
    }
}

extension DemoChallenge {
    /// Nil for rounds the screens don't show yet: finished, cancelled, or that never started.
    init?(server: ServerChallenge, me: UUID, now: Date = .now) {
        guard server.status == .upcoming || server.status == .active,
              let timezone = TimeZone(identifier: server.timezone) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timezone
        let parts = server.startsOn.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let start = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: start).day
        else { return nil }

        let members = server.members.sorted { $0.acceptedRulesAt < $1.acceptedRulesAt }
        let people = members.enumerated().map { index, member in
            DemoMember(
                id: member.userID == me ? Self.meID : member.userID?.uuidString ?? "former-\(index)",
                name: member.userID == nil ? "Former member"
                    : member.profile.flatMap { $0.displayName.isEmpty ? nil : $0.displayName } ?? "New member",
                weekCount: 0, verifiedTotal: 0)
        }
        self.init(
            id: server.id.uuidString, name: server.name,
            currentWeek: server.status == .active ? min(max(-days, 0) / 7 + 1, server.durationWeeks) : 0,
            durationWeeks: server.durationWeeks, weeklyTarget: server.weeklyTarget, stake: server.stake,
            members: people, posts: [],
            chat: zip(members, people).map { member, person in
                DemoChatItem(id: person.id,
                             time: member.acceptedRulesAt.formatted(.dateTime.weekday().hour().minute()),
                             kind: .system(text: person.isMe ? "You're in" : "\(person.name) is in",
                                           symbol: "person.badge.plus", alert: false))
            },
            startsIn: server.status == .upcoming ? max(days, 1) : 0,
            openSeats: min(3, max(0, 8 - people.count)),
            code: server.code)
    }
}

extension DemoChallenge: Equatable {
    /// Compares what the server can change.
    static func == (a: Self, b: Self) -> Bool {
        a.id == b.id && a.currentWeek == b.currentWeek && a.startsIn == b.startsIn
            && a.members.map(\.id) == b.members.map(\.id) && a.members.map(\.name) == b.members.map(\.name)
    }
}

/// One Sign in with Apple request. The nonce ties Apple's answer to this request.
struct AppleSignIn {
    let nonce = (UUID().uuidString + UUID().uuidString).replacingOccurrences(of: "-", with: "")

    var request: ASAuthorizationAppleIDRequest {
        let request = ASAuthorizationAppleIDProvider().createRequest()
        request.requestedScopes = [.fullName, .email]
        request.nonce = SHA256.hash(data: Data(nonce.utf8)).map { String(format: "%02x", $0) }.joined()
        return request
    }
}
