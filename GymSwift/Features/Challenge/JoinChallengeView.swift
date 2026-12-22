import SwiftUI

/// Join a real challenge: open the invite link or type the code, see the rules and the stake, then "I'm in".
/// Joining is accepting the rules shown here.
struct JoinChallengeView: View {
    let account: Account
    let onJoined: () -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var codeFocused: Bool
    @State private var code = ""
    @State private var invite: InvitePreview?
    @State private var message: String?
    @State private var busy = false

    /// From a link there is nothing to type.
    private let hasLink: Bool
    private static let codeLength = InviteLink.codeLength

    init(account: Account, code: String = "", onJoined: @escaping () -> Void) {
        self.account = account
        self.onJoined = onJoined
        hasLink = !code.isEmpty
        _code = State(initialValue: code)
    }

    var body: some View {
        ZStack {
            GymBackground()
            VStack(alignment: .leading, spacing: 22) {
                Button { dismiss() } label: {
                    Image(systemName: "arrow.left")
                        .foregroundStyle(GymPalette.ink)
                        .frame(width: 46, height: 46)
                        .gymGlass(in: Circle())
                }
                .accessibilityLabel("Go back")
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text(hasLink ? "You're invited." : "Enter a code.")
                            .font(BrandType.title(38))
                            .foregroundStyle(GymPalette.ink)
                        if !hasLink {
                            Text("Got a link? Tap it again and there's nothing to type. You'll see the rules before you're in.")
                                .font(.body)
                                .foregroundStyle(GymPalette.muted)
                            TextField("Challenge code", text: $code)
                                .textInputAutocapitalization(.characters)
                                .autocorrectionDisabled()
                                .submitLabel(.done)
                                .focused($codeFocused)
                                .font(.title3.bold().monospaced())
                                .padding(18)
                                .shadSurface()
                                .accessibilityLabel("Challenge code")
                                .onChange(of: code) { _, text in
                                    let clean = String(InviteLink.clean(text).prefix(Self.codeLength))
                                    if clean != text { code = clean }
                                }
                        }
                        if let invite { card(invite) }
                        if let problem = message ?? invite?.problem {
                            Label(problem, systemImage: "exclamationmark.circle")
                                .font(.subheadline)
                                .foregroundStyle(GymPalette.ink)
                        }
                        if busy { ProgressView().frame(maxWidth: .infinity) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 26)
                }
                .scrollIndicators(.hidden)
                if invite == nil, message != nil, code.count == Self.codeLength, !busy {
                    GlassAction(title: "Try again", symbol: "arrow.clockwise") { Task { await look(up: code) } }
                }
                PrimaryAction(title: "I'm in", symbol: "hand.thumbsup",
                              enabled: invite != nil && invite?.problem == nil && !busy) {
                    Task { await join() }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 12)
        }
        .interactiveDismissDisabled(busy)
        .task(id: code) { await look(up: code) }
    }

    private func card(_ invite: InvitePreview) -> some View {
        GymCard {
            VStack(alignment: .leading, spacing: 16) {
                Text(invite.inviterName.flatMap { $0.isEmpty ? nil : "\($0.uppercased()) INVITED YOU" } ?? "YOU'RE INVITED")
                    .font(.caption.bold())
                    .tracking(1.3)
                    .foregroundStyle(GymPalette.accent)
                Text(invite.name)
                    .font(.title2.bold())
                Label(invite.weeklyGoal.map { "\($0) visits per week" } ?? "Most visits wins", systemImage: "calendar")
                Label("\(invite.durationWeeks) weeks", systemImage: "clock")
                Label("Photo check-ins", systemImage: "camera")
                Label(invite.stake, systemImage: "trophy")
                if invite.problem == nil {
                    if let start = invite.startLabel() { Label(start, systemImage: "flag.checkered") }
                    Label("Nobody can leave once it starts", systemImage: "lock")
                }
            }
            .font(.subheadline)
            .foregroundStyle(GymPalette.ink)
        }
    }

    private func look(up code: String) async {
        invite = nil
        message = nil
        guard code.count == Self.codeLength else { return }
        codeFocused = false
        busy = true
        defer { busy = false }
        do {
            let found = try await account.preview(code: code)
            guard !Task.isCancelled else { return }
            invite = found
            if found == nil { message = BackendMessage.unknownCode }
        } catch {
            if !Task.isCancelled { message = BackendMessage.text(for: error) }
        }
    }

    private func join() async {
        busy = true
        defer { busy = false }
        message = nil
        do {
            if try await account.join(code: code) { onJoined() } else { message = BackendMessage.unknownCode }
        } catch {
            message = BackendMessage.text(for: error)
        }
    }
}
