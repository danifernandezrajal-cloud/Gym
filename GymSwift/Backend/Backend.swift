import Foundation
import Supabase

/// Everything the app asks of the server. The app never computes results that count.
protocol Backend {
    /// The person signed in on this iPhone, if any. Works offline.
    var currentUserID: UUID? { get }
    func signInWithApple(idToken: String, nonce: String) async throws
    func signOut() async throws
    func profile() async throws -> ServerProfile
    func setDisplayName(_ name: String) async throws
    func challenges() async throws -> [ServerChallenge]
    func createChallenge(_ draft: ChallengeDraft, timezone: String) async throws
    /// Nil when the code doesn't exist.
    func previewInvite(code: String) async throws -> InvitePreview?
    /// False when the code doesn't exist.
    func joinChallenge(code: String) async throws -> Bool
    /// Safe to repeat with the same id: it counts once.
    func checkIn(id: UUID, photo: Data, caption: String) async throws
    /// Replaces the profile photo and returns where it is.
    func setAvatar(_ photo: Data) async throws -> String
    func photo(_ ref: PhotoRef) async throws -> Data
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
        /// Nil once the person deleted their account.
        let userID: UUID?
        let acceptedRulesAt: Date
        let profile: ServerProfile?
        var visits: [Visit]
        enum CodingKeys: String, CodingKey {
            case userID = "user_id", acceptedRulesAt = "accepted_rules_at", profile = "profiles"
            case visits = "challenge_visits"
        }
    }

    enum Status: String, Decodable {
        case cancelled, upcoming, active, finished
        case notStarted = "not_started"
    }

    let id: UUID
    let name: String
    let weeklyTarget: Int
    let durationWeeks: Int
    let stake: String
    let timezone: String
    /// Local day in `timezone`, "yyyy-MM-dd".
    let startsOn: String
    let code: String
    let status: Status
    var members: [Member]

    enum CodingKeys: String, CodingKey {
        case id, name, stake, timezone, code
        case weeklyTarget = "weekly_target", durationWeeks = "duration_weeks", startsOn = "starts_on"
        case status = "challenge_status", members = "challenge_members"
    }

    static let columns = """
        id,name,weekly_target,duration_weeks,stake,timezone,starts_on,code,challenge_status,\
        challenge_members(user_id,accepted_rules_at,profiles(display_name,avatar_path),\
        challenge_visits(day,week,check_ins(id,checked_in_at,caption)))
        """
}

struct InvitePreview: Decodable, Equatable {
    let name: String
    let inviterName: String?
    let weeklyTarget: Int
    let durationWeeks: Int
    let stake: String
    let status: ServerChallenge.Status
    let isFull: Bool

    enum CodingKeys: String, CodingKey {
        case name, stake, status
        case inviterName = "inviter_name", weeklyTarget = "weekly_target"
        case durationWeeks = "duration_weeks", isFull = "is_full"
    }

    /// Why this invite can't be accepted, or nil when it can.
    var problem: String? {
        switch status {
        case .upcoming: isFull ? BackendMessage.text(for: "challenge_full") : nil
        case .cancelled: BackendMessage.text(for: "challenge_cancelled")
        case .active, .finished, .notStarted: BackendMessage.text(for: "challenge_already_started")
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
        case "challenge_full": "This challenge is full: 8 people are already in."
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
            .order("starts_on").order("created_at").execute().value
    }

    func createChallenge(_ draft: ChallengeDraft, timezone: String) async throws {
        struct Params: Encodable {
            let p_name, p_stake, p_stake_kind, p_timezone: String
            let p_weekly_target, p_duration_weeks: Int
        }
        try await client.rpc("create_challenge", params: Params(
            p_name: draft.name, p_stake: draft.stake, p_stake_kind: draft.stakeKind == .reward ? "reward" : "forfeit",
            p_timezone: timezone, p_weekly_target: draft.weeklyTarget, p_duration_weeks: draft.durationWeeks
        )).execute()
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

    private func upload(_ data: Data, to ref: PhotoRef) async throws {
        try await client.storage.from(ref.bucket.rawValue)
            .upload(ref.path, data: data, options: FileOptions(contentType: "image/jpeg"))
    }

    private func removePhotos(in bucket: PhotoRef.Bucket, except kept: String? = nil) async throws {
        let files = client.storage.from(bucket.rawValue)
        let folder = try folder()
        while true {
            let names = try await files.list(path: folder, options: SearchOptions(limit: 100))
                .map(\.name).filter { $0 != kept }
            if names.isEmpty { return }
            let removed = try await files.remove(paths: names.map { "\(folder)/\($0)" })
            if removed.isEmpty { throw URLError(.cannotRemoveFile) }
        }
    }

    /// Postgres writes ids in lowercase and the access rules compare them as text.
    private func folder() throws -> String { try userID().uuidString.lowercased() }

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
