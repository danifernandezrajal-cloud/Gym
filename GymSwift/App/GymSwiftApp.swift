import SwiftUI

@main
struct GymSwiftApp: App {
    @UIApplicationDelegateAdaptor private var push: PushDelegate
    @AppStorage("gym_swift_demo_name") private var demoName = ""
    @AppStorage(Appearance.key) private var appearance = Appearance.system
    @StateObject private var account = Account.forLaunch()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        if ProcessInfo.processInfo.arguments.contains("-reset-demo-for-ui-tests") {
            UserDefaults.standard.removeObject(forKey: "gym_swift_demo_name")
            ProfilePhoto.remove()
            LocalChallenge.remove()
            UserDefaults.standard.removeObject(forKey: Appearance.key)
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if account.isLive {
                    live
                } else if demoName.isEmpty {
                    OnboardingFlow(demoName: $demoName)
                } else {
                    MainTabs(name: demoName) {
                        ProfilePhoto.remove()
                        LocalChallenge.remove()
                        demoName = ""
                    }
                }
            }
            .environmentObject(account)
            .onOpenURL { account.open($0) }
            .alert(account.gone.first?.title ?? "",
                   isPresented: Binding(get: { account.gone.first != nil },
                                        set: { if !$0, let gone = account.gone.first { account.dismissGone(gone.id) } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(account.gone.first?.message ?? "")
            }
            .preferredColorScheme(appearance.scheme)
        }
    }

    @ViewBuilder
    private var live: some View {
        Group {
            switch account.phase {
            case .loading:
                ZStack {
                    GymBackground()
                    BrandWordmark(height: 60)
                }
            case .failed:
                ZStack {
                    GymBackground()
                    VStack(spacing: 20) {
                        Text("Can't reach allin.")
                            .font(BrandType.display(30))
                            .foregroundStyle(GymPalette.ink)
                        Text("Check your connection and try again.")
                            .foregroundStyle(GymPalette.muted)
                        PrimaryAction(title: "Try again", symbol: "arrow.clockwise") { Task { await account.retry() } }
                    }
                    .padding(24)
                }
            case .signedOut, .signedIn:
                if account.isInside {
                    MainTabs(name: account.name) { Task { await account.signOut() } }
                        .task { await account.startNotifications() }
                } else {
                    OnboardingFlow(demoName: $demoName)
                }
            }
        }
        .task(id: scenePhase) {
            if scenePhase == .active { await account.refresh() }
        }
    }
}

private enum MainTab: String, CaseIterable {
    case challenge = "Challenge", you = "You"

    var symbol: String {
        switch self {
        case .challenge: "flag.checkered"
        case .you: "person"
        }
    }
}

private struct MainTabs: View {
    let name: String
    let reset: () -> Void
    @State private var selection: MainTab = .challenge
    @State private var showingCheckIn = false
    @State private var roundMode: RoundMode = .race
    @State private var challengeID = ""
    @State private var typing = false
    @State private var joining: InviteLink?
    @EnvironmentObject private var account: Account

    var body: some View {
        Group {
                switch selection {
                case .challenge:
                    // The navigation stack doesn't pass the inset below on to its pages.
                    RoundView(name: name, selectedID: $challengeID, mode: $roundMode,
                              barHeight: typing ? 0 : 66)
                case .you: ProfileView(name: name, reset: reset)
                }
            }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        // Content scrolls under the glass. Out of the way while writing, so the message field
        // sits on the keyboard.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !typing && !(selection == .challenge && roundMode == .chat) { bar }
        }
        .background(GymBackground())
        .tint(GymPalette.ink)
        .sensoryFeedback(.selection, trigger: selection)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in typing = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in typing = false }
        .fullScreenCover(isPresented: $showingCheckIn) {
            CheckInSheet()
        }
        .sheet(item: $joining) { link in
            JoinChallengeView(account: account, code: link.code) { joining = nil }
        }
        .onChange(of: account.invite, initial: true) { _, link in
            guard let link else { return }
            account.invite = nil
            selection = .challenge
            // The link stays in the group chat, so people already in tap it too.
            let mine = DemoChallenge.all + DemoChallenge.upcoming + DemoChallenge.finished
            if let challenge = mine.first(where: { $0.code == link.code }) {
                challengeID = challenge.id
                roundMode = .race
            } else {
                joining = link
            }
        }
    }

    private var bar: some View {
        HStack {
            HStack(spacing: 4) {
                ForEach(MainTab.allCases, id: \.self) { tab in
                    let selected = tab == selection
                    Button {
                        selection = tab
                    } label: {
                        Label(tab.rawValue, systemImage: tab.symbol)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(selected ? GymPalette.ink : GymPalette.muted)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .background(selected ? GymPalette.ink.opacity(0.08) : .clear, in: Capsule())
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .padding(4)
            .gymGlass(in: Capsule())
            Spacer()
            Button {
                showingCheckIn = true
            } label: {
                Image(systemName: "camera.fill")
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(GymPalette.background)
                    .frame(width: 54, height: 54)
                    .gymGlass(in: Circle(), tint: GymPalette.ink)
            }
            .accessibilityLabel("Check in")
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }
}
