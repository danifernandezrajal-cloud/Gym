import Foundation
import Supabase

/// Everything the app asks of the server. The app never computes results that count.
protocol Backend {
    /// The person signed in on this iPhone, if any. Works offline.
    var currentUserID: UUID? { get }
    func signInWithApple(idToken: String, nonce: String) async throws
    /// An account with no Apple ID behind it. Fails unless the server allows anonymous sign-ins.
    func signInAnonymously() async throws
    func signOut() async throws
    func profile() async throws -> ServerProfile
    func setDisplayName(_ name: String) async throws
    func challenges() async throws -> [ServerChallenge]
    func createChallenge(_ draft: ChallengeDraft, timezone: String) async throws
    /// For the creator, once a friend is in: it starts today.
    func startChallengeNow(_ id: UUID) async throws
    /// Nil when the code doesn't exist.
    func previewInvite(code: String) async throws -> InvitePreview?
    /// False when the code doesn't exist.
    func joinChallenge(code: String) async throws -> Bool
    /// Safe to repeat with the same id: it counts once.
    func checkIn(id: UUID, photo: Data, caption: String) async throws
    /// Replaces the profile photo and returns where it is.
    func setAvatar(_ photo: Data) async throws -> String
    func photo(_ ref: PhotoRef) async throws -> Data
    /// Only for the challenge's creator. Nil removes it.
    func setChallengePhoto(_ photo: Data?, for challenge: UUID) async throws
    /// Safe to repeat with the same id: it posts once.
    func sendMessage(id: UUID, _ text: String, to challenge: UUID) async throws
    /// One per person and photo: a new one takes the place of the last.
    func react(_ emoji: String, to checkIn: UUID, in challenge: UUID, on: Bool) async throws
    func leaveChallenge(_ id: UUID) async throws
    func cancelChallenge(_ id: UUID) async throws
    func createRematch(of id: UUID, stake: Stake) async throws
    /// False for servers that can't send notifications.
    var sendsNotifications: Bool { get }
    func registerPushToken(_ token: String, sandbox: Bool) async throws
    func removePushToken(_ token: String) async throws
    func saveNotificationSettings(_ settings: NotificationPrefs.Saved) async throws
    func nudge(_ person: UUID, in challenge: UUID, line: NudgeLine) async throws
    /// Kept for review, and hidden from whoever reported it.
    func report(_ kind: ReportKind, _ target: UUID, reason: ReportReason) async throws
    /// The people this person blocked: their messages and photos are hidden, their visits still count.
    func blocked() async throws -> [UUID]
    func block(_ person: UUID) async throws
    func unblock(_ person: UUID) async throws
    /// True when the account was made with Sign in with Apple.
    var usesApple: Bool { get }
    /// Takes away allin's access to the person's Apple ID, with a fresh code from Apple.
    func revokeApple(authorizationCode: String) async throws
    func deleteAccount() async throws
}

struct ServerProfile: Decodable, Equatable {
    var displayName: String
    var avatarPath: String?
    enum CodingKeys: String, CodingKey { case displayName = "display_name", avatarPath = "avatar_path" }
}

struct ServerChallenge: Decodable, Equatable {
    struct Member: Decodable, Equatable {
        struct Visit: Decodable, Equatable {
            struct CheckIn: Decodable, Equatable {
                let id: UUID
                let checkedInAt: Date
                let caption: String?
                enum CodingKeys: String, CodingKey { case id, caption, checkedInAt = "checked_in_at" }
            }
            /// Local day in the challenge's timezone, "yyyy-MM-dd".
            let day: String
            let week: Int
            /// Nil once the person deleted their account.
            let checkIn: CheckIn?
            enum CodingKeys: String, CodingKey { case day, week, checkIn = "check_ins" }
        }
        let id: UUID
        /// Nil once the person deleted their account.
        let userID: UUID?
        let acceptedRulesAt: Date
        let profile: ServerProfile?
        var visits: [Visit]
        enum CodingKeys: String, CodingKey {
            case id, userID = "user_id", acceptedRulesAt = "accepted_rules_at", profile = "profiles"
            case visits = "challenge_visits"
        }
    }

    struct Message: Decodable, Equatable {
        let id: UUID
        let userID: UUID
        let body: String
        let createdAt: Date
        enum CodingKeys: String, CodingKey { case id, body, userID = "user_id", createdAt = "created_at" }
    }

    struct Reaction: Decodable, Equatable {
        let checkInID: UUID
        let userID: UUID
        let emoji: String
        enum CodingKeys: String, CodingKey { case emoji, checkInID = "check_in_id", userID = "user_id" }
    }

    struct Result: Decodable, Equatable {
        let memberID: UUID
        let visits: Int
        let won: Bool
        let pays: Bool
        enum CodingKeys: String, CodingKey { case visits, won, pays, memberID = "member_id" }
    }

    enum Status: String, Decodable {
        case cancelled, upcoming, active, finished
        case notStarted = "not_started"
    }

    let id: UUID
    let name: String
    /// Nil when there is no weekly goal and whoever goes most wins.
    let weeklyGoal: Int?
    let durationWeeks: Int
    let stake: String
    let timezone: String
    /// Local day in `timezone`, "yyyy-MM-dd".
    let startsOn: String
    let code: String
    let status: Status
    /// Nil once the creator deleted their account.
    var creatorID: UUID?
    /// Nil when that part wasn't set, or the challenge is older than the two parts.
    var winnerStake: String?
    var loserStake: String?
    var members: [Member]
    var messages: [Message] = []
    var reactions: [Reaction] = []
    /// Best first. Nil until the round is over.
    var results: [Result]?
    /// Nil when nobody started a rematch, or it can't be joined any more.
    var rematchCode: String?
    /// The crew's photo, set by the creator.
    var photoPath: String?

    enum CodingKeys: String, CodingKey {
        case id, name, stake, timezone, code
        case creatorID = "creator_id", winnerStake = "winner_stake", loserStake = "loser_stake", messages = "challenge_messages"
        case reactions = "check_in_reactions", results = "challenge_results", rematchCode = "rematch_code"
        case photoPath = "photo_path"
        case weeklyGoal = "weekly_target", durationWeeks = "duration_weeks", startsOn = "starts_on"
        case status = "challenge_status", members = "challenge_members"
    }

    /// As the app counts it: `GymRules.noGoal` when there is no weekly goal.
    var weeklyTarget: Int { weeklyGoal ?? GymRules.noGoal }

    static let columns = """
        id,creator_id,name,weekly_target,duration_weeks,stake,winner_stake,loser_stake,timezone,starts_on,code,photo_path,\
        challenge_status,challenge_results,rematch_code,\
        challenge_messages(id,user_id,body,created_at),check_in_reactions(check_in_id,user_id,emoji),\
        challenge_members(id,user_id,accepted_rules_at,profiles(display_name,avatar_path),\
        challenge_visits(day,week,check_ins(id,checked_in_at,caption)))
        """
}

struct InvitePreview: Decodable, Equatable {
    let name: String
    let inviterName: String?
    /// Nil when there is no weekly goal.
    let weeklyGoal: Int?
    let durationWeeks: Int
    let stake: String
    let status: ServerChallenge.Status
    let isFull: Bool
    /// The start day (2027-01-05) where the challenge was made.
    let startsOn: String
    let timezone: String

    enum CodingKeys: String, CodingKey {
        case name, stake, status, timezone
        case startsOn = "starts_on"
        case inviterName = "inviter_name", weeklyGoal = "weekly_target"
        case durationWeeks = "duration_weeks", isFull = "is_full"
    }

    var weeklyTarget: Int { weeklyGoal ?? GymRules.noGoal }

    /// Its day may have come with nobody else in: then it starts with the first friend.
    func startLabel(now: Date = .now) -> String? {
        let parts = startsOn.split(separator: "-").compactMap { Int($0) }
        var calendar = Calendar(identifier: .gregorian)
        guard parts.count == 3, let zone = TimeZone(identifier: timezone) else { return nil }
        calendar.timeZone = zone
        guard let start = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])),
              let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: start).day else { return nil }
        return days <= 0 ? "Starts when you join" : GymRules.startLabel(daysUntilStart: days)
    }

    /// Why this invite can't be accepted, or nil when it can.
    var problem: String? {
        switch status {
        case .upcoming: isFull ? BackendMessage.text(for: "challenge_full") : nil
        case .cancelled: BackendMessage.text(for: "challenge_cancelled")
        case .notStarted: BackendMessage.text(for: "challenge_expired")
        case .active, .finished: BackendMessage.text(for: "challenge_already_started")
        }
    }
}

/// What to tell the person when the server says no.
enum BackendMessage {
    static let unknownCode = "That code doesn't exist. Check it with your friend."

    static func text(for code: String) -> String {
        switch code {
        case "too_many_attempts": "Too many codes tried. Wait 15 minutes and try again."
        case "challenge_cancelled": "This challenge was cancelled. Ask your friend for a new one."
        case "challenge_already_started": "This challenge has already started, so nobody else can join."
        case "already_checked_in_today": "You already checked in today. One visit a day counts."
        case "no_active_challenge": "None of your challenges is running right now, so this visit can't count."
        case "already_nudged_today": "You already nudged them today."
        case "not_found": "That's no longer there."
        case "invalid_report": "That report isn't available. Update the app and try again."
        case "invalid_nudge": "That nudge isn't available. Update the app and try again."
        case "rematch_exists": "The rematch has already been set up."
        case "creator_must_cancel": "You created this challenge, so cancel it instead."
        case "challenge_full": "This challenge is full: 8 people are already in."
        case "needs_a_friend": "A friend has to join before it can start."
        case "challenge_expired": "This challenge waited too long for a friend. Ask for a new one."
        case "invalid_start_day": "Pick a start day from today up to 60 days ahead."
        case "not_the_creator": "Only whoever created this challenge can change its photo."
        default: "Something went wrong. Check your connection and try again."
        }
    }

    static func text(for error: Error) -> String {
        #if DEBUG
        print("allin backend:", error)
        #endif
        return text(for: (error as? PostgrestError)?.message ?? "")
    }
}

struct SupabaseBackend: Backend {
    private let client: SupabaseClient

    /// Nil when the app was built without a project: see Config/Supabase.xcconfig.
    init?(bundle: Bundle = .main) {
        guard let host = bundle.object(forInfoDictionaryKey: "SUPABASE_HOST") as? String, !host.isEmpty,
              let key = bundle.object(forInfoDictionaryKey: "SUPABASE_PUBLISHABLE_KEY") as? String, !key.isEmpty,
              let url = URL(string: "https://\(host)") else { return nil }
        client = SupabaseClient(supabaseURL: url, supabaseKey: key)
    }

    var currentUserID: UUID? { client.auth.currentUser?.id }

    func signInWithApple(idToken: String, nonce: String) async throws {
        try await client.auth.signInWithIdToken(credentials: .init(provider: .apple, idToken: idToken, nonce: nonce))
    }

    func signInAnonymously() async throws {
        try await client.auth.signInAnonymously()
    }

    func signOut() async throws {
        try await client.auth.signOut(scope: .local)
    }

    func profile() async throws -> ServerProfile {
        try await client.from("profiles").select("display_name,avatar_path")
            .eq("id", value: userID()).single().execute().value
    }

    func setDisplayName(_ name: String) async throws {
        // Reading the row back makes a write that changed nothing fail instead of passing silently.
        try await client.from("profiles").update(["display_name": name])
            .eq("id", value: userID()).select("id").single().execute()
    }

    func challenges() async throws -> [ServerChallenge] {
        try await client.from("challenges").select(ServerChallenge.columns)
            .order("starts_on").order("created_at")
            .order("created_at", ascending: false, referencedTable: "challenge_messages")
            .limit(60, referencedTable: "challenge_messages")
            .execute().value
    }

    func createChallenge(_ draft: ChallengeDraft, timezone: String) async throws {
        struct Params: Encodable {
            let p_name, p_stake, p_stake_kind, p_winner_stake, p_loser_stake, p_timezone, p_starts_on: String
            /// Sent as null for no weekly goal: the server needs the key either way.
            let p_weekly_target: Int?
            let p_duration_weeks: Int

            enum CodingKeys: CodingKey {
                case p_name, p_stake, p_stake_kind, p_winner_stake, p_loser_stake, p_timezone, p_starts_on
                case p_weekly_target, p_duration_weeks
            }

            func encode(to encoder: Encoder) throws {
                var c = encoder.container(keyedBy: CodingKeys.self)
                try c.encode(p_name, forKey: .p_name)
                try c.encode(p_stake, forKey: .p_stake)
                try c.encode(p_stake_kind, forKey: .p_stake_kind)
                try c.encode(p_winner_stake, forKey: .p_winner_stake)
                try c.encode(p_loser_stake, forKey: .p_loser_stake)
                try c.encode(p_timezone, forKey: .p_timezone)
                try c.encode(p_starts_on, forKey: .p_starts_on)
                try c.encode(p_weekly_target, forKey: .p_weekly_target)
                try c.encode(p_duration_weeks, forKey: .p_duration_weeks)
            }
        }
        try await client.rpc("create_challenge", params: Params(
            p_name: draft.name, p_stake: draft.stake.text, p_stake_kind: draft.stake.serverKind,
            p_winner_stake: draft.stake.winner, p_loser_stake: draft.stake.loser,
            p_timezone: timezone, p_starts_on: draft.startDayText,
            p_weekly_target: GymRules.hasGoal(draft.weeklyTarget) ? draft.weeklyTarget : nil,
            p_duration_weeks: draft.durationWeeks
        )).execute()
    }

    func startChallengeNow(_ id: UUID) async throws {
        try await client.rpc("start_challenge_now", params: ["p_challenge_id": id.uuidString]).execute()
    }

    func previewInvite(code: String) async throws -> InvitePreview? {
        let rows: [InvitePreview] = try await client.rpc("preview_invite", params: ["p_code": code]).execute().value
        return rows.first
    }

    func joinChallenge(code: String) async throws -> Bool {
        let id: UUID? = try await client.rpc("join_challenge", params: ["p_code": code]).execute().value
        return id != nil
    }

    func checkIn(id: UUID, photo: Data, caption: String) async throws {
        var uploadError: Error?
        do {
            try await upload(photo, to: .init(bucket: .checkIns, path: "\(folder())/\(id.uuidString.lowercased()).jpg"))
        } catch {
            // On a retry the photo may be there already. The server knows: it answers photo_missing.
            uploadError = error
        }
        do {
            try await client.rpc("check_in", params: ["p_id": id.uuidString, "p_caption": caption]).execute()
        } catch let error as PostgrestError where error.message == "photo_missing" {
            throw uploadError ?? error
        }
    }

    func setAvatar(_ photo: Data) async throws -> String {
        // A new name each time, so nobody keeps seeing the old photo.
        let name = "\(UUID().uuidString.lowercased()).jpg"
        let path = "\(try folder())/\(name)"
        try await upload(photo, to: .init(bucket: .avatars, path: path))
        try await client.from("profiles").update(["avatar_path": path])
            .eq("id", value: userID()).select("id").single().execute()
        try? await removePhotos(in: .avatars, except: name)
        return path
    }

    func photo(_ ref: PhotoRef) async throws -> Data {
        try await client.storage.from(ref.bucket.rawValue).download(path: ref.path)
    }

    func setChallengePhoto(_ photo: Data?, for challenge: UUID) async throws {
        struct Params: Encodable {
            let p_challenge_id: String
            let p_path: String?
        }
        let folder = challenge.uuidString.lowercased()
        var kept: String?
        if let photo {
            // A new name each time, so nobody keeps seeing the old photo.
            let name = "\(UUID().uuidString.lowercased()).jpg"
            try await upload(photo, to: .init(bucket: .challengePhotos, path: "\(folder)/\(name)"))
            kept = name
        }
        try await client.rpc("set_challenge_photo",
                             params: Params(p_challenge_id: challenge.uuidString, p_path: kept.map { "\(folder)/\($0)" }))
            .execute()
        try? await removePhotos(in: .challengePhotos, folder: folder, except: kept)
    }

    private func upload(_ data: Data, to ref: PhotoRef) async throws {
        try await client.storage.from(ref.bucket.rawValue)
            .upload(ref.path, data: data, options: FileOptions(contentType: "image/jpeg"))
    }

    private func removePhotos(in bucket: PhotoRef.Bucket, folder other: String? = nil, except kept: String? = nil) async throws {
        let files = client.storage.from(bucket.rawValue)
        let folder = try other ?? self.folder()
        while true {
            let names = try await files.list(path: folder, options: SearchOptions(limit: 100))
                .map(\.name).filter { $0 != kept }
            if names.isEmpty { return }
            let removed = try await files.remove(paths: names.map { "\(folder)/\($0)" })
            if removed.isEmpty { throw URLError(.cannotRemoveFile) }
        }
    }

    func sendMessage(id: UUID, _ text: String, to challenge: UUID) async throws {
        do {
            try await client.from("challenge_messages")
                .insert(["id": id.uuidString, "challenge_id": challenge.uuidString, "body": text]).execute()
        } catch let error as PostgrestError where error.code == "23505" {
            // An earlier try did arrive.
        }
    }

    func react(_ emoji: String, to checkIn: UUID, in challenge: UUID, on: Bool) async throws {
        let table = client.from("check_in_reactions")
        if on {
            do {
                try await table.insert(["challenge_id": challenge.uuidString, "check_in_id": checkIn.uuidString, "emoji": emoji]).execute()
            } catch let error as PostgrestError where error.code == "23505" {}
        } else {
            try await table.delete().eq("challenge_id", value: challenge).eq("check_in_id", value: checkIn)
                .eq("user_id", value: userID()).eq("emoji", value: emoji).execute()
        }
    }

    var sendsNotifications: Bool { true }

    func registerPushToken(_ token: String, sandbox: Bool) async throws {
        struct Params: Encodable { let p_token: String; let p_sandbox: Bool }
        try await client.rpc("register_push_token", params: Params(p_token: token, p_sandbox: sandbox)).execute()
    }

    func removePushToken(_ token: String) async throws {
        try await client.rpc("remove_push_token", params: ["p_token": token]).execute()
    }

    func saveNotificationSettings(_ settings: NotificationPrefs.Saved) async throws {
        try await client.rpc("save_notification_settings", params: settings).execute()
    }

    func nudge(_ person: UUID, in challenge: UUID, line: NudgeLine) async throws {
        try await client.rpc("nudge", params: [
            "p_challenge_id": challenge.uuidString, "p_user_id": person.uuidString, "p_line": line.rawValue
        ]).execute()
    }

    func report(_ kind: ReportKind, _ target: UUID, reason: ReportReason) async throws {
        try await client.rpc("report", params: [
            "p_kind": kind.rawValue, "p_target": target.uuidString, "p_reason": reason.rawValue
        ]).execute()
    }

    func blocked() async throws -> [UUID] {
        struct Row: Decodable { let blocked_id: UUID }
        let rows: [Row] = try await client.from("blocks").select("blocked_id").execute().value
        return rows.map(\.blocked_id)
    }

    func block(_ person: UUID) async throws {
        try await client.from("blocks").insert(["blocked_id": person.uuidString]).execute()
    }

    func unblock(_ person: UUID) async throws {
        try await client.from("blocks").delete().eq("blocked_id", value: person.uuidString).execute()
    }

    func leaveChallenge(_ id: UUID) async throws {
        try await client.rpc("leave_challenge", params: ["p_challenge_id": id.uuidString]).execute()
    }

    func cancelChallenge(_ id: UUID) async throws {
        try await client.rpc("cancel_challenge", params: ["p_challenge_id": id.uuidString]).execute()
    }

    func createRematch(of id: UUID, stake: Stake) async throws {
        try await client.rpc("create_rematch", params: [
            "p_challenge_id": id.uuidString, "p_stake": stake.text, "p_stake_kind": stake.serverKind,
            "p_winner_stake": stake.winner, "p_loser_stake": stake.loser
        ]).execute()
    }

    /// Postgres writes ids in lowercase and the access rules compare them as text.
    private func folder() throws -> String { try userID().uuidString.lowercased() }

    var usesApple: Bool { client.auth.currentUser?.identities?.contains { $0.provider == "apple" } ?? false }

    func revokeApple(authorizationCode: String) async throws {
        try await client.functions.invoke("revoke-apple", options: .init(body: ["authorization_code": authorizationCode]))
    }

    func deleteAccount() async throws {
        try await removePhotos(in: .checkIns)
        try await removePhotos(in: .avatars)
        try await client.rpc("delete_account").execute()
        // The account is gone, so the server may refuse this; the session on the iPhone goes anyway.
        try? await client.auth.signOut(scope: .local)
    }

    private func userID() throws -> UUID {
        guard let id = currentUserID else { throw URLError(.userAuthenticationRequired) }
        return id
    }
}

private extension Stake {
    /// The server still asks for one; no screen shows it.
    var serverKind: String { trimmed.loser.isEmpty ? "reward" : "forfeit" }
}
