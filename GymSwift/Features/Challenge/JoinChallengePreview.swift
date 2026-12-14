import SwiftUI

struct JoinChallengePreview: View {
    let onExplore: () -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var codeFocused: Bool
    @State private var code = ""

    private var matchesSample: Bool {
        code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "MADRID24"
    }

    var body: some View {
        ZStack {
            GymBackground()
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "arrow.left")
                            .foregroundStyle(GymPalette.ink)
                            .frame(width: 46, height: 46)
                            .gymGlass(in: Circle())
                    }
                    .accessibilityLabel("Go back")
                    Spacer()
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("Enter a code.")
                            .font(BrandType.title(38))
                            .foregroundStyle(GymPalette.ink)
                        Text("Ask your friend for the code, or open the link they sent you.")
                            .font(.body)
                            .foregroundStyle(GymPalette.muted)
                        TextField("Challenge code", text: $code)
                            .textInputAutocapitalization(.characters)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .focused($codeFocused)
                            .onSubmit { codeFocused = false }
                            .font(.title3.bold().monospaced())
                            .padding(18)
                            .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 17))
                            .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(GymPalette.line))
                            .accessibilityLabel("Challenge code")
                            .onChange(of: code) { _, text in
                                if text.count > 16 { code = String(text.prefix(16)) }
                            }
                        if matchesSample {
                            preview
                        } else {
                            GymCard {
                                Text("Example code: MADRID24")
                                    .font(.subheadline)
                                    .foregroundStyle(GymPalette.muted)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 26)
                }
                .scrollIndicators(.hidden)
                PrimaryAction(title: "I'm in", symbol: "hand.thumbsup", enabled: matchesSample) {
                    onExplore()
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 12)
        }
    }

    private var preview: some View {
        GymCard {
            VStack(alignment: .leading, spacing: 16) {
                Text("YOU'RE INVITED")
                    .font(.caption.bold())
                    .tracking(1.3)
                    .foregroundStyle(GymPalette.accent)
                Text("Madrid Grind")
                    .font(.title2.bold())
                    .foregroundStyle(GymPalette.ink)
                Text("4 people · 4 visits per week · 4 weeks")
                    .font(.subheadline)
                    .foregroundStyle(GymPalette.muted)
                HStack(spacing: -7) {
                    ForEach(DemoChallenge.madrid.members) { member in
                        PersonAvatar(name: member.name, size: 38)
                    }
                }
                Label("At least 90% verified completion", systemImage: "checkmark.seal")
                Label("2 jokers per person", systemImage: "shield")
                Label("Photo check-ins", systemImage: "camera")
                Label("Loser buys dinner", systemImage: "trophy")
            }
            .font(.subheadline)
            .foregroundStyle(GymPalette.ink)
        }
    }
}

/// What friends see when they get the invite: who invited them, the rules and the stake,
/// and the code. Example challenges have no server code, so they show a placeholder.
struct InviteCard: View {
    let challengeName: String
    let host: String
    let weeklyTarget: Int
    let weeks: Int
    let stake: String
    var code: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                MyAvatar(name: host, size: 28)
                Text("\(host) invited you")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GymPalette.ink)
                Spacer()
                Text("YOU'RE INVITED")
                    .font(.caption2.bold())
                    .tracking(1.2)
                    .foregroundStyle(GymPalette.accent)
            }
            Text(challengeName)
                .font(BrandType.display(30))
                .tracking(-0.8)
                .foregroundStyle(GymPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("\(weeklyTarget) visits a week · \(weeks) weeks · photo check-ins")
                .font(.subheadline)
                .foregroundStyle(GymPalette.muted)
            Label(stake, systemImage: "trophy.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(GymPalette.ink)
                .labelStyle(InviteStakeLabel())
            HStack {
                Text("CODE")
                    .font(.caption.bold())
                    .tracking(1.3)
                    .foregroundStyle(GymPalette.muted)
                Spacer()
                Text(code ?? GymRules.inviteCode(for: challengeName))
                    .font(.system(.title3, design: .monospaced).weight(.bold))
                    .foregroundStyle(GymPalette.ink)
            }
            .padding(14)
            .background(GymPalette.raised, in: RoundedRectangle(cornerRadius: 14))
            .accessibilityElement(children: .combine)
        }
        .padding(18)
        .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(GymPalette.line))
    }
}

private struct InviteStakeLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 8) {
            configuration.icon.foregroundStyle(GymPalette.accent)
            configuration.title
        }
    }
}

/// Who is in so far, with open seats for the friends still to join.
struct CrewLobby: View {
    let me: String
    let others: [DemoMember]
    let openSeats: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Who's in", detail: others.isEmpty ? "Starts when a friend joins" : "\(others.count + 1) in")
            HStack(alignment: .top, spacing: 14) {
                seat(name: "You") { MyAvatar(name: me, size: 50) }
                ForEach(Array(others.prefix(4).enumerated()), id: \.offset) { _, person in
                    seat(name: person.name) { PersonAvatar(name: person.name, size: 50, photoPath: person.avatarPath) }
                }
                ForEach(0..<openSeats, id: \.self) { _ in
                    seat(name: "Waiting", muted: true) {
                        Circle()
                            .strokeBorder(GymPalette.soft, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                            .frame(width: 50, height: 50)
                            .overlay(Image(systemName: "plus").foregroundStyle(GymPalette.muted))
                    }
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(others.isEmpty
                ? "Only you so far. Waiting for friends to join."
                : "You, \(others.map(\.name).joined(separator: ", ")) are in.")
        }
    }

    private func seat<Avatar: View>(name: String, muted: Bool = false, @ViewBuilder avatar: () -> Avatar) -> some View {
        VStack(spacing: 6) {
            avatar()
            Text(name)
                .font(.caption.weight(muted ? .regular : .semibold))
                .foregroundStyle(muted ? GymPalette.muted : GymPalette.ink)
        }
    }
}

/// Invite more friends to a challenge that already exists (from Round).
struct InviteSheet: View {
    let challenge: DemoChallenge
    let me: String
    @Environment(\.dismiss) private var dismiss
    @State private var showingNotice = false

    var body: some View {
        ZStack {
            GymBackground()
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Spacer()
                    Button("Close", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .foregroundStyle(GymPalette.ink)
                        .frame(width: 44, height: 44)
                        .gymGlass(in: Circle())
                        .accessibilityLabel("Close")
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        Text("Bring someone in.")
                            .font(BrandType.display(36))
                            .tracking(-1)
                            .foregroundStyle(GymPalette.ink)
                        Text(challenge.code == nil
                             ? "New friends join from next week, with the same rules and stake."
                             : "Friends see the rules before they're in. Nobody can join after day one.")
                            .font(.body)
                            .foregroundStyle(GymPalette.muted)
                            .fixedSize(horizontal: false, vertical: true)
                        InviteCard(challengeName: challenge.name, host: me,
                                   weeklyTarget: challenge.weeklyTarget, weeks: challenge.durationWeeks,
                                   stake: challenge.stake, code: challenge.code)
                        CrewLobby(me: me,
                                  others: challenge.members.filter { !$0.isMe },
                                  openSeats: 0)
                    }
                }
                .scrollIndicators(.hidden)
                ShareInviteAction(challenge: challenge) { showingNotice = true }
            }
            .padding(.horizontal, 22)
            .padding(.top, 16)
            .padding(.bottom, 12)
        }
        .inviteNotice(isPresented: $showingNotice)
    }
}

/// Shares the real code. Example challenges have none, so they explain that instead.
struct ShareInviteAction: View {
    let challenge: DemoChallenge?
    let explain: () -> Void

    var body: some View {
        if let challenge, let code = challenge.code {
            ShareLink(item: "Join \u{201C}\(challenge.name)\u{201D} on allin: \(challenge.weeklyTarget) gym visits a week for \(challenge.durationWeeks) weeks. At stake: \(challenge.stake). Your code: \(code)") {
                Label("Share invite", systemImage: "square.and.arrow.up")
                    .font(BrandType.title(17))
                    .foregroundStyle(GymPalette.background)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 56)
                    .background(GymPalette.ink, in: Capsule())
            }
        } else {
            PrimaryAction(title: "Share invite", symbol: "square.and.arrow.up", action: explain)
        }
    }
}

extension View {
    /// Invites need accounts and real codes, so sharing says so instead of sending a code that
    /// doesn't work.
    func inviteNotice(isPresented: Binding<Bool>) -> some View {
        alert("Invites aren't available yet", isPresented: isPresented) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was sent. Invites arrive with accounts, so this code doesn't work yet.")
        }
    }
}
