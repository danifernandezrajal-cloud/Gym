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

private enum MainTab: Hashable {
    case today, round, you
}

private struct MainTabs: View {
    let name: String
    let reset: () -> Void
    @EnvironmentObject private var account: Account
    @State private var selection: MainTab = .today
    @State private var showingCheckIn = false
    @State private var roundMode: RoundMode = .race

    var body: some View {
        Group {
            if #available(iOS 26.1, *) {
                TabView(selection: $selection) {
                    Tab("Today", systemImage: "sun.max.fill", value: MainTab.today) {
                        HomeView(name: name, checkIn: openCheckIn, openChat: openChat, openRound: openRound)
                    }
                    Tab("Round", systemImage: "flag.checkered", value: MainTab.round) {
                        RoundView(checkIn: openCheckIn, mode: $roundMode)
                    }
                    Tab("You", systemImage: "person.crop.circle.fill", value: MainTab.you) {
                        ProfileView(name: name, reset: reset)
                    }
                }
                // Only when a visit would count, and not in You or over the chat.
                .tabViewBottomAccessory(isEnabled: DemoChallenge.canCheckIn && selection != .you
                                        && !(selection == .round && roundMode == .chat)) {
                    CheckInButton(action: openCheckIn)
                }
            } else {
                TabView(selection: $selection) {
                    HomeView(name: name, checkIn: openCheckIn, openChat: openChat, openRound: openRound)
                        .tabItem { Label("Today", systemImage: "sun.max.fill") }
                        .tag(MainTab.today)
                    RoundView(checkIn: openCheckIn, mode: $roundMode)
                        .tabItem { Label("Round", systemImage: "flag.checkered") }
                        .tag(MainTab.round)
                    ProfileView(name: name, reset: reset)
                        .tabItem { Label("You", systemImage: "person.crop.circle.fill") }
                        .tag(MainTab.you)
                }
            }
        }
        .tint(GymPalette.accent)
        .sensoryFeedback(.selection, trigger: selection)
        .fullScreenCover(isPresented: $showingCheckIn) {
            CheckInSheet()
        }
    }

    private func openCheckIn() {
        showingCheckIn = true
    }

    private func openRound() {
        roundMode = .race
        selection = .round
    }

    private func openChat() {
        roundMode = .chat
        selection = .round
    }
}
