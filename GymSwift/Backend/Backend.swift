import Foundation
import Supabase

/// Everything the app asks of the server. The app never computes results that count.
protocol Backend {
    /// The person signed in on this iPhone, if any. Works offline.
    var currentUserID: UUID? { get }
    func signInWithApple(idToken: String, nonce: String) async throws
    func signOut() async throws
    func displayName() async throws -> String
    func setDisplayName(_ name: String) async throws
    func challenges() async throws -> [ServerChallenge]
    func createChallenge(_ draft: ChallengeDraft, timezone: String) async throws
    /// Nil when the code doesn't exist.
    func previewInvite(code: String) async throws -> InvitePreview?
    /// False when the code doesn't exist.
    func joinChallenge(code: String) async throws -> Bool
    func deleteAccount() async throws
}

struct ServerChallenge: Decodable, Equatable {
    struct Member: Decodable, Equatable {
        struct Profile: Decodable, Equatable {
            let displayName: String
            enum CodingKeys: String, CodingKey { case displayName = "display_name" }
        }
        /// Nil once the person deleted their account.
        let userID: UUID?
        let acceptedRulesAt: Date
        let profile: Profile?
        enum CodingKeys: String, CodingKey {
            case userID = "user_id", acceptedRulesAt = "accepted_rules_at", profile = "profiles"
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
    let members: [Member]

    enum CodingKeys: String, CodingKey {
        case id, name, stake, timezone, code
        case weeklyTarget = "weekly_target", durationWeeks = "duration_weeks", startsOn = "starts_on"
        case status = "challenge_status", members = "challenge_members"
    }

    static let columns = """
        id,name,weekly_target,duration_weeks,stake,timezone,starts_on,code,challenge_status,\
        challenge_members(user_id,accepted_rules_at,profiles(display_name))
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

    func displayName() async throws -> String {
        struct Row: Decodable { let display_name: String }
        let row: Row = try await client.from("profiles").select("display_name")
            .eq("id", value: userID()).single().execute().value
        return row.display_name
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

    func deleteAccount() async throws {
        try await client.rpc("delete_account").execute()
        // The account is gone, so the server may refuse this; the session on the iPhone goes anyway.
        try? await client.auth.signOut(scope: .local)
    }

    private func userID() throws -> UUID {
        guard let id = currentUserID else { throw URLError(.userAuthenticationRequired) }
        return id
    }
}
