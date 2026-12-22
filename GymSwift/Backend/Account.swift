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
    /// Running and upcoming challenges. The screens read them through `DemoChallenge`.
    @Published private var shown: [DemoChallenge] = [] {
        didSet { DemoChallenge.live = shown }
    }

    private let backend: Backend?
    private let photos: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 80_000_000
        return cache
    }()
    private var syncingPhoto = false
    /// Loads overlap (the chat asks every few seconds): an older answer must not replace a newer one.
    private var loadsStarted = 0
    private var newestLoad = 0
    private var avatarPath: String?
    private var pushToken: String?
    /// What `shown` was made from, to leave the screens alone when nothing changed.
    private var loaded: (challenges: [ServerChallenge], day: Date)?

    /// Member ids of the people this person blocked.
    @Published private(set) var blocked: Set<String> = []
    /// Challenges that went away without the person doing it, to tell them once.
    @Published private(set) var gone: [GoneChallenge] = []

    /// An invite link the person tapped, until they join or close it.
    @Published var invite: InviteLink?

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
        if arguments.contains("-fake-backend") {
            let account = Account(backend: FakeBackend())
            // UI tests can't tap a link in another app.
            if let link = arguments.firstIndex(of: "-open-link").flatMap({ URL(string: arguments[$0 + 1]) }) { account.open(link) }
            return account
        }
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

    func signInAnonymously() async throws {
        guard let backend else { return }
        // A session may already exist if loading failed on an earlier try.
        if backend.currentUserID == nil { try await backend.signInAnonymously() }
        try await load()
        hasSavedName = !name.isEmpty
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

    /// Starts a challenge today, for its creator, once a friend is in.
    func startNow(_ challenge: DemoChallenge) async throws {
        guard let backend, let id = UUID(uuidString: challenge.id) else { return }
        try await backend.startChallengeNow(id)
        try? await load()
    }

    /// Example data has no real invites, so there a link does nothing.
    func open(_ url: URL) {
        if isLive, let link = InviteLink(url: url) { invite = link }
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

    /// Counts today's visit. Once the server has it, a failed reload doesn't make it fail.
    func checkIn(id: UUID, photo: UIImage, caption: String) async throws {
        guard let backend, let data = photo.jpeg(maxPixels: 1600) else { throw CocoaError(.fileReadCorruptFile) }
        try await backend.checkIn(id: id, photo: data, caption: caption)
        try? await load()
    }

    /// Like a check-in, once the server has it a failed reload doesn't make it fail.
    func send(id: UUID, _ text: String, to challenge: DemoChallenge) async throws {
        guard let backend, let challengeID = UUID(uuidString: challenge.id) else { return }
        try await backend.sendMessage(id: id, text, to: challengeID)
        try? await load()
    }

    func react(_ emoji: String, to checkIn: String, in challenge: DemoChallenge, on: Bool) async throws {
        guard let backend, let checkInID = UUID(uuidString: checkIn), let challengeID = UUID(uuidString: challenge.id) else { return }
        try await backend.react(emoji, to: checkInID, in: challengeID, on: on)
        try? await load()
    }

    /// Once the person is in a challenge: that's when notifications make sense.
    func startNotifications() async {
        guard let backend, backend.sendsNotifications else { return }
        PushDelegate.onToken = { [weak self] token in
            Task { @MainActor in
                guard let self, backend.currentUserID != nil else { return }
                self.pushToken = token
                try? await backend.registerPushToken(token, sandbox: PushDelegate.isSandbox)
            }
        }
        await PushDelegate.register()
        try? await saveNotificationSettings()
    }

    func saveNotificationSettings() async throws {
        try await backend?.saveNotificationSettings(NotificationPrefs.saved())
    }

    /// Also posted in the crew's chat, so it shows there after the refresh.
    func nudge(_ member: DemoMember, in challenge: DemoChallenge, line: NudgeLine) async throws {
        guard let backend, let person = UUID(uuidString: member.id), let id = UUID(uuidString: challenge.id) else { return }
        try await backend.nudge(person, in: id, line: line)
        await refresh()
    }

    /// The server hides it from this person straight away, so the reload takes it off the screen.
    func report(_ kind: ReportKind, target: String, reason: ReportReason) async throws {
        guard let backend, let id = UUID(uuidString: target) else { return }
        try await backend.report(kind, id, reason: reason)
        try? await load()
    }

    func block(_ person: String) async throws {
        guard let backend, let id = UUID(uuidString: person) else { return }
        if !blocked.contains(person) { try await backend.block(id) }
        try? await load()
    }

    func unblock(_ person: String) async throws {
        guard let backend, let id = UUID(uuidString: person) else { return }
        try await backend.unblock(id)
        try? await load()
    }

    /// Leaves a challenge that hasn't started, or cancels it for everyone if this person created it.
    func leave(_ challenge: DemoChallenge) async throws {
        guard let backend, let id = UUID(uuidString: challenge.id) else { return }
        if challenge.createdByMe { try await backend.cancelChallenge(id) } else { try await backend.leaveChallenge(id) }
        await refresh()
    }

    func rematch(_ challenge: DemoChallenge, stake: Stake) async throws {
        guard let backend, let id = UUID(uuidString: challenge.id) else { return }
        do {
            try await backend.createRematch(of: id, stake: stake)
        } catch {
            // A friend may have been faster: show theirs.
            try? await load()
            throw error
        }
        try? await load()
    }

    /// Sets the crew's photo, or removes it with nil. Only the challenge's creator can.
    func setPhoto(_ image: UIImage?, for challenge: DemoChallenge) async throws {
        guard let backend, let id = UUID(uuidString: challenge.id) else { return }
        var data: Data?
        if let image {
            guard let jpeg = image.jpeg(maxPixels: 800) else { throw CocoaError(.fileWriteUnknown) }
            data = jpeg
        }
        try await backend.setChallengePhoto(data, for: id)
        await refresh()
    }

    func photo(_ ref: PhotoRef) async -> UIImage? {
        let key = "\(ref.bucket.rawValue)/\(ref.path)" as NSString
        if let image = photos.object(forKey: key) { return image }
        guard let data = try? await backend?.photo(ref) else { return nil }
        let side: CGFloat = ref.bucket == .checkIns ? 1200 : 400
        guard let image = await Task.detached(operation: { UIImage.downsampled(data, maxPixels: side) }).value else { return nil }
        photos.setObject(image, forKey: key, cost: Int(image.size.width * image.size.height * 4))
        return image
    }

    /// Keeps the profile photo the same here and on the server. A new one that couldn't be
    /// sent is sent the next time the app opens.
    func syncProfilePhoto() async {
        // Two uploads at once would delete each other's photo.
        guard !syncingPhoto, let backend, let me = backend.currentUserID else { return }
        syncingPhoto = true
        let version = ProfilePhoto.version
        defer {
            syncingPhoto = false
            if version != ProfilePhoto.version, ProfilePhoto.needsUpload { Task { await syncProfilePhoto() } }
        }
        if let local = ProfilePhoto.current {
            guard avatarPath == nil || ProfilePhoto.needsUpload, let data = local.jpeg(maxPixels: 640) else { return }
            guard let path = try? await backend.setAvatar(data), backend.currentUserID == me else { return }
            avatarPath = path
            // Unless another one was chosen meanwhile.
            if version == ProfilePhoto.version { ProfilePhoto.needsUpload = false }
        } else if let avatarPath {
            let image = await photo(.init(bucket: .avatars, path: avatarPath))
            if let image, backend.currentUserID == me, ProfilePhoto.current == nil {
                try? ProfilePhoto.save(image)
                ProfilePhoto.needsUpload = false
            }
        }
    }

    func signOut() async {
        // This iPhone must stop getting this person's notifications.
        if let pushToken { try? await backend?.removePushToken(pushToken) }
        pushToken = nil
        try? await backend?.signOut()
        clear()
    }

    /// Whether deleting needs Apple to confirm, so its access can be taken away too.
    var usesApple: Bool { backend?.usesApple ?? false }

    func deleteAccount(appleCode: String? = nil) async throws {
        // Apple asks apps to revoke Sign in with Apple when the account goes. If that fails,
        // the account is still deleted: removing the person's data matters more.
        if let appleCode { try? await backend?.revokeApple(authorizationCode: appleCode) }
        try await backend?.deleteAccount()
        clear()
    }

    private func load() async throws {
        guard let backend, let me = backend.currentUserID else { return }
        loadsStarted += 1
        let number = loadsStarted
        async let loadedProfile = backend.profile()
        async let loadedChallenges = backend.challenges()
        async let loadedBlocked = backend.blocked()
        let (profile, challenges, blockedIDs) = try await (loadedProfile, loadedChallenges, loadedBlocked)
        // Signed out meanwhile, or a later load already arrived.
        guard backend.currentUserID == me, number > newestLoad else { return }
        newestLoad = number
        avatarPath = profile.avatarPath
        keepName(profile.displayName)
        let nowBlocked = Set(blockedIDs.map(\.uuidString))
        if blocked != nowBlocked { blocked = nowBlocked }
        let today = Calendar.current.startOfDay(for: .now)
        if loaded?.challenges != challenges || loaded?.day != today {
            loaded = (challenges, today)
            shown = challenges.compactMap { DemoChallenge(server: $0, me: me) }
            gone = GoneChallenge.find(in: challenges, me: me, seen: GoneChallenge.seen)
        }
        Task { await syncProfilePhoto() }
    }

    /// The person saw the notice: it doesn't come back.
    func dismissGone(_ id: UUID) {
        GoneChallenge.seen.insert(id.uuidString)
        gone.removeAll { $0.id == id }
    }

    private func keepName(_ newName: String) {
        if name != newName { name = newName }
        UserDefaults.standard.set(newName, forKey: LocalAccount.nameKey)
    }

    private func clear() {
        LocalAccount.erase()
        name = ""
        hasSavedName = false
        shown = []
        gone = []
        blocked = []
        created = nil
        avatarPath = nil
        loaded = nil
        photos.removeAllObjects()
        isInside = false
        phase = .signedOut
    }
}

extension DemoChallenge {
    /// Days a finished round stays on screen.
    private static let daysShownAfterEnd = 30

    /// Nil for rounds the screens don't show: cancelled, never started, or finished long ago.
    init?(server: ServerChallenge, me: UUID, now: Date = .now) {
        guard [.upcoming, .active, .finished].contains(server.status),
              let timezone = TimeZone(identifier: server.timezone) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timezone
        let parts = server.startsOn.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let start = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: start).day
        else { return nil }
        if server.status == .finished, -days > server.durationWeeks * 7 + Self.daysShownAfterEnd { return nil }

        let currentWeek = server.status != .upcoming ? min(max(-days, 0) / 7 + 1, server.durationWeeks) : 0
        let today = calendar.dateComponents([.year, .month, .day], from: now)
        let todayText = String(format: "%04d-%02d-%02d", today.year ?? 0, today.month ?? 0, today.day ?? 0)

        // Which days of this week someone went, counted from the week's first day.
        func weekdays(_ member: ServerChallenge.Member) -> Set<Int> {
            Set(member.visits.filter { $0.week == currentWeek }.compactMap { visit in
                let parts = visit.day.split(separator: "-").compactMap { Int($0) }
                guard parts.count == 3,
                      let day = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
                      let offset = calendar.dateComponents([.day], from: start, to: day).day else { return nil }
                return offset % 7
            })
        }

        let members = server.members.sorted { $0.acceptedRulesAt < $1.acceptedRulesAt }
        let people = members.enumerated().map { index, member in
            let history = (0..<currentWeek).map { week in member.visits.filter { $0.week == week + 1 }.count }
            return DemoMember(
                id: member.userID == me ? Self.meID : member.userID?.uuidString ?? "former-\(index)",
                name: member.userID == nil ? "Former member"
                    : member.profile.flatMap { $0.displayName.isEmpty ? nil : $0.displayName } ?? "New member",
                weekCount: history.last ?? 0,
                // Extra visits don't carry over to another week.
                verifiedTotal: history.reduce(0) { $0 + min($1, server.weeklyTarget) },
                history: history,
                wentToday: member.visits.contains { $0.day == todayText },
                weekdays: weekdays(member),
                avatarPath: member.profile?.avatarPath)
        }

        var dated: [(date: Date, item: DemoChatItem)] = []
        var posts: [(date: Date, post: DemoPost)] = []
        for (member, person) in zip(members, people) {
            dated.append((member.acceptedRulesAt, DemoChatItem(
                id: person.id, time: Self.time(member.acceptedRulesAt),
                kind: .system(text: person.isMe ? "You're in" : "\(person.name) is in", symbol: "person.badge.plus", alert: false))))
            guard let userID = member.userID else { continue }
            for visit in member.visits {
                guard let checkIn = visit.checkIn else { continue }
                let nth = member.visits.filter { $0.week == visit.week && $0.day <= visit.day }.count
                let photo = PhotoRef(bucket: .checkIns, path: "\(userID.uuidString)/\(checkIn.id.uuidString).jpg".lowercased())
                let time = Self.time(checkIn.checkedInAt)
                let label = server.weeklyGoal.map { "\(nth)/\($0)" } ?? "\(nth) this week"
                dated.append((checkIn.checkedInAt, DemoChatItem(
                    id: checkIn.id.uuidString, time: time,
                    kind: .checkIn(person: person.name, visit: label, caption: checkIn.caption ?? "",
                                   reactions: Self.reactions(to: checkIn.id, in: server, me: me)),
                    photo: photo, avatarPath: person.avatarPath, memberID: person.id)))
                posts.append((checkIn.checkedInAt, DemoPost(
                    id: checkIn.id.uuidString, person: person.name, visit: label, time: time, reactions: "",
                    caption: checkIn.caption ?? "", photo: photo, avatarPath: person.avatarPath, date: checkIn.checkedInAt)))
            }
        }
        for message in server.messages {
            let author = zip(members, people).first { $0.0.userID == message.userID }?.1
            dated.append((message.createdAt, DemoChatItem(
                id: message.id.uuidString, time: Self.time(message.createdAt),
                kind: .message(person: author?.name ?? "Former member", text: message.body),
                avatarPath: author?.avatarPath, isMine: message.userID == me, memberID: author?.id)))
        }
        dated.sort { $0.date < $1.date }
        posts.sort { $0.date > $1.date }

        self.init(
            id: server.id.uuidString, name: server.name,
            currentWeek: currentWeek,
            durationWeeks: server.durationWeeks, weeklyTarget: server.weeklyTarget, stake: server.stake,
            members: people, posts: posts.prefix(1).map(\.post),
            // Enough to catch up without loading every photo of a long round.
            chat: dated.suffix(60).map(\.item),
            startsIn: server.status == .upcoming ? max(days, 0) : 0,
            waitingForFriend: server.status == .upcoming && days <= 0,
            firstWeekday: (calendar.component(.weekday, from: start) + 5) % 7,
            dayInWeek: server.status == .active ? max(-days, 0) % 7 : 0,
            openSeats: min(3, max(0, 8 - people.count)),
            code: server.code,
            myWeekdays: members.first { $0.userID == me }.map(weekdays) ?? [],
            createdByMe: server.creatorID == me,
            result: server.results.map { results in
                DemoResult(
                    rows: results.compactMap { row in
                        zip(members, people).first { $0.0.id == row.memberID }
                            .map { .init(member: $0.1, visits: row.visits, won: row.won, pays: row.pays) }
                    },
                    goal: server.weeklyTarget * server.durationWeeks,
                    stake: Stake(winner: server.winnerStake ?? "", loser: server.loserStake ?? ""))
            },
            rematchCode: server.rematchCode,
            photoPath: server.photoPath,
            endsAt: calendar.date(byAdding: .day, value: server.durationWeeks * 7, to: start))
    }

    private static func reactions(to checkIn: UUID, in server: ServerChallenge, me: UUID) -> [DemoReaction] {
        let all = server.reactions.filter { $0.checkInID == checkIn }
        return DemoReaction.choices.compactMap { emoji in
            let same = all.filter { $0.emoji == emoji }
            return same.isEmpty ? nil : .init(emoji: emoji, count: same.count, mine: same.contains { $0.userID == me })
        }
    }

    private static func time(_ date: Date) -> String {
        date.formatted(Calendar.current.isDateInToday(date)
            ? .dateTime.hour().minute()
            : .dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
    }
}

/// Asks Apple once more before deleting an account, for a short-lived code the server uses
/// to revoke allin's access. Nil when the person cancels.
@MainActor
enum AppleConfirm {
    static func code(using controller: AuthorizationController) async throws -> String? {
        let request = ASAuthorizationAppleIDProvider().createRequest()
        let result: ASAuthorizationResult
        do {
            result = try await controller.performRequest(request)
        } catch let error as ASAuthorizationError where error.code == .canceled {
            return nil
        }
        guard case .appleID(let credential) = result,
              let code = credential.authorizationCode.flatMap({ String(data: $0, encoding: .utf8) }) else {
            throw ASAuthorizationError(.invalidResponse)
        }
        return code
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

/// A challenge that went away without the person doing it: cancelled by whoever made it, or
/// never started because nobody else joined in time.
struct GoneChallenge: Identifiable, Equatable {
    let id: UUID
    let name: String
    let expired: Bool

    var title: String { expired ? "\u{201C}\(name)\u{201D} never started" : "\u{201C}\(name)\u{201D} was cancelled" }
    var message: String { expired ? "Nobody else joined in time." : "Whoever created it called it off." }

    /// The ones already told, kept on this iPhone.
    static var seen: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "gone_challenges_seen") ?? []) }
        set { UserDefaults.standard.set(Array(newValue), forKey: "gone_challenges_seen") }
    }

    /// Whoever cancelled a challenge already knows, so only the others are told.
    static func find(in challenges: [ServerChallenge], me: UUID, seen: Set<String>) -> [GoneChallenge] {
        challenges.compactMap { c in
            guard !seen.contains(c.id.uuidString) else { return nil }
            switch c.status {
            case .notStarted: return GoneChallenge(id: c.id, name: c.name, expired: true)
            case .cancelled where c.creatorID != me: return GoneChallenge(id: c.id, name: c.name, expired: false)
            default: return nil
            }
        }
    }
}
