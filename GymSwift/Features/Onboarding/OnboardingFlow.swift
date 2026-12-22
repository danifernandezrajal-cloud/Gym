import AuthenticationServices
import SwiftUI

/// Onboarding, with as little friction as possible:
/// welcome → see the invite (or set up a challenge) → "I'm in" → name, and for a new challenge,
/// inviting the crew. Nobody is asked to sign in.
/// With a server, an anonymous account is made behind the scenes, and an invite can only be seen
/// with one, so joining is name → code and rules → "I'm in". Sign in with Apple only shows if the
/// server doesn't allow anonymous accounts.
private enum OnboardingStage: Int, CaseIterable {
    case welcome, signIn, profile, invite
}

private enum OnboardingPath: String, Identifiable {
    case join, create
    var id: String { rawValue }
}

struct OnboardingFlow: View {
    @Binding var demoName: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var nameFocused: Bool
    @State private var stage: OnboardingStage = .welcome
    @State private var name = ""
    @State private var sheet: OnboardingPath?
    @State private var chosenPath: OnboardingPath = .join
    @State private var draft = ChallengeDraft()
    @State private var showingInviteNotice = false
    @EnvironmentObject private var account: Account
    @Environment(\.authorizationController) private var authorization
    @State private var busy = false
    @State private var problem: String?

    private var validName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// A returning person skips the name step, so their saved name is the one to show.
    private var myName: String { account.isLive ? account.name : validName }

    var body: some View {
        ZStack {
            GymBackground()
            VStack(alignment: .leading, spacing: 20) {
                // A real challenge already exists at the invite step: going back would create another.
                if stage != .welcome, !(account.isLive && stage == .invite) {
                    HStack {
                        Button {
                            nameFocused = false
                            move(to: stage == .invite ? .profile : .welcome)
                        } label: {
                            Image(systemName: "arrow.left")
                                .font(.headline)
                                .foregroundStyle(GymPalette.ink)
                                .frame(width: 48, height: 48)
                                .gymGlass(in: Circle())
                        }
                        .accessibilityLabel("Go back")
                        Spacer()
                    }
                }

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        switch stage {
                        case .welcome: welcome
                        case .signIn: signIn
                        case .profile: profile
                        case .invite: invite
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
                .scrollIndicators(.hidden)

                footer
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 12)
        }
        .sensoryFeedback(.selection, trigger: stage)
        .sheet(item: $sheet) { path in
            switch path {
            case .join:
                if account.isLive {
                    JoinChallengeView(account: account, code: account.invite?.code ?? "") {
                        sheet = nil
                        account.invite = nil
                        account.enter()
                    }
                    .id(account.invite)
                    .onDisappear { account.invite = nil }
                } else {
                    JoinChallengePreview { committed(to: .join) }
                }
            case .create:
                ChallengeSetupPreview { created in
                    draft = created
                    committed(to: .create)
                }
            }
        }
        .onChange(of: account.invite, initial: true) { _, link in
            // Someone inviting their own crew sees it when they get to their challenge.
            guard link != nil, stage != .invite else { return }
            chosenPath = .join
            if sheet == .create { sheet = nil }
            if stage == .welcome, sheet == nil, !busy { continueLive() }
        }
        .disabled(busy)
        .overlay { if busy { ProgressView().controlSize(.large) } }
        .alert("That didn't work", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    // MARK: Stages

    private var welcome: some View {
        VStack(alignment: .leading, spacing: 22) {
            ZStack {
                RoundedRectangle(cornerRadius: 34)
                    .fill(GymPalette.surface)
                RoundedRectangle(cornerRadius: 34)
                    .strokeBorder(GymPalette.line)
                BrandWordmark(height: 80)
            }
            .frame(height: 220)
            .accessibilityHidden(true)

            Text("All in.\nTogether.")
                .font(BrandType.display(46))
                .tracking(-1.8)
                .foregroundStyle(GymPalette.ink)
                .minimumScaleFactor(0.75)
                .fixedSize(horizontal: false, vertical: true)
            Text("Go to the gym with your friends, prove it with a photo, and put something on the line.")
                .font(.body)
                .foregroundStyle(GymPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var signIn: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(chosenPath == .join ? "Lock in\nyour spot." : "Last step.")
                .font(BrandType.display(40))
                .tracking(-1.4)
                .foregroundStyle(GymPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Sign in so your visits, photos and streak stay yours, on any iPhone. No password.")
                .font(.body)
                .foregroundStyle(GymPalette.muted)
                .fixedSize(horizontal: false, vertical: true)

            if !account.isLive || chosenPath == .create {
                GymCard {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(chosenPath == .join ? "Madrid Grind" : draft.name)
                                .font(BrandType.title(17))
                                .foregroundStyle(GymPalette.ink)
                            Text(chosenPath == .join ? "4 per week · Loser buys dinner" : "\(GymRules.perWeek(draft.weeklyTarget)) · Invite friends right after")
                                .font(.caption)
                                .foregroundStyle(GymPalette.muted)
                        }
                        Spacer(minLength: 8)
                        if chosenPath == .join {
                            HStack(spacing: -8) {
                                ForEach(DemoChallenge.madrid.members.prefix(4)) { member in
                                    PersonAvatar(name: member.name, size: 30)
                                        .overlay(Circle().strokeBorder(GymPalette.surface, lineWidth: 2))
                                }
                            }
                            .accessibilityHidden(true)
                        }
                    }
                }
            }
        }
    }

    private var invite: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("Get your\ncrew in.")
                .font(BrandType.display(40))
                .tracking(-1.4)
                .foregroundStyle(GymPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Send the invite to your group chat. Friends see the rules before they're in, and the round starts once one of them joins.")
                .font(.body)
                .foregroundStyle(GymPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
            InviteCard(challengeName: draft.name.trimmingCharacters(in: .whitespacesAndNewlines),
                       host: myName, weeklyTarget: draft.weeklyTarget,
                       weeks: draft.durationWeeks, stake: draft.stake.text, code: account.created?.code)
            CrewLobby(me: myName, others: [], openSeats: 3)
        }
        .inviteNotice(isPresented: $showingInviteNotice)
    }

    private var profile: some View {
        VStack(alignment: .leading, spacing: 22) {
            Text("What should your\ncrew call you?")
                .font(BrandType.display(36))
                .tracking(-1.2)
                .foregroundStyle(GymPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Your friends see your name and photo on the race. The photo is optional.")
                .font(.body)
                .foregroundStyle(GymPalette.muted)
            ProfilePhotoPicker(name: validName.isEmpty ? "?" : validName, size: 96)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
            TextField("Your name", text: $name)
                .textContentType(.nickname)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .focused($nameFocused)
                .font(.title3)
                .foregroundStyle(GymPalette.ink)
                .padding(18)
                .shadSurface()
                .accessibilityLabel("Your name")
                .onChange(of: name) { _, newValue in
                    if newValue.count > 30 { name = String(newValue.prefix(30)) }
                }
        }
    }

    // MARK: Footer

    @ViewBuilder
    private var footer: some View {
        VStack(spacing: 12) {
            switch stage {
            case .welcome:
                PrimaryAction(title: "Join with an invite", symbol: "envelope.open") {
                    if account.isLive {
                        chosenPath = .join
                        continueLive()
                    } else {
                        sheet = .join
                    }
                }
                GlassAction(title: "Start a challenge", symbol: "plus") { sheet = .create }
            case .signIn:
                AppleSignInButton { run { try await signInWithApple() } }
            case .profile:
                PrimaryAction(title: "Continue", symbol: "arrow.right", enabled: !validName.isEmpty) {
                    nameFocused = false
                    if account.isLive {
                        run {
                            try await account.setName(validName)
                            try await finishLive()
                        }
                    } else if chosenPath == .create {
                        move(to: .invite)
                    } else {
                        LocalChallenge.remove()
                        demoName = validName
                    }
                }
            case .invite:
                ShareInviteAction(challenge: account.created) { showingInviteNotice = true }
                GlassAction(title: account.isLive ? "Go to my challenge" : "I'll invite them later",
                            symbol: account.isLive ? "arrow.right" : "clock") {
                    if account.isLive {
                        account.enter()
                        return
                    }
                    LocalChallenge(draft: draft).save()
                    demoName = validName
                }
            }
        }
    }

    private func committed(to path: OnboardingPath) {
        sheet = nil
        chosenPath = path
        if account.isLive { continueLive() } else { move(to: .profile) }
    }

    // MARK: Real accounts

    /// The next thing missing: the account, the name, or the challenge itself.
    private func continueLive() {
        if account.phase != .signedIn {
            run {
                do {
                    try await account.signInAnonymously()
                } catch {
                    return move(to: .signIn)
                }
                try await afterSignIn()
            }
        } else {
            run { try await afterSignIn() }
        }
    }

    private func signInWithApple() async throws {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fake-backend") {
            try await account.signIn(idToken: "", nonce: "", appleName: "")
            return try await afterSignIn()
        }
        #endif
        let attempt = AppleSignIn()
        let result: ASAuthorizationResult
        do {
            result = try await authorization.performRequest(attempt.request)
        } catch let error as ASAuthorizationError where error.code == .canceled {
            return
        }
        guard case .appleID(let credential) = result,
              let token = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else {
            throw ASAuthorizationError(.invalidResponse)
        }
        try await account.signIn(idToken: token, nonce: attempt.nonce,
                                 appleName: credential.fullName?.givenName ?? "")
        try await afterSignIn()
    }

    private func afterSignIn() async throws {
        if account.hasSavedName {
            try await finishLive()
        } else {
            if name.isEmpty { name = String(account.name.prefix(30)) }
            move(to: .profile)
        }
    }

    private func finishLive() async throws {
        switch chosenPath {
        case .join:
            // Back on a new iPhone: their challenges are already here.
            if account.hasChallenges {
                account.enter()
            } else {
                move(to: .welcome)
                sheet = .join
            }
        case .create:
            try await account.create(draft)
            move(to: .invite)
        }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        busy = true
        Task {
            do { try await work() } catch { problem = BackendMessage.text(for: error) }
            busy = false
        }
    }

    private func move(to next: OnboardingStage) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.28)) { stage = next }
    }
}

/// Black on light and white on dark, per Apple's guidelines.
private struct AppleSignInButton: View {
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: "apple.logo").font(.system(size: 19, weight: .medium))
                Text("Continue with Apple")
                    .font(.system(size: 17, weight: .semibold))
            }
            .foregroundStyle(scheme == .dark ? Color.black : .white)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 56)
            .background(scheme == .dark ? Color.white : .black, in: Capsule())
        }
        .accessibilityLabel("Continue with Apple")
    }
}
