import SwiftUI

@main
struct GymSwiftApp: App {
    @AppStorage("gym_swift_demo_name") private var demoName = ""

    init() {
        if ProcessInfo.processInfo.arguments.contains("-reset-demo-for-ui-tests") {
            UserDefaults.standard.removeObject(forKey: "gym_swift_demo_name")
            ProfilePhoto.remove()
            LocalChallenge.remove()
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if demoName.isEmpty {
                    OnboardingFlow(demoName: $demoName)
                } else {
                    MainTabs(name: demoName) {
                        ProfilePhoto.remove()
                        LocalChallenge.remove()
                        demoName = ""
                    }
                }
            }
        }
    }
}

private enum MainTab: Hashable {
    case today, round, you
}

private struct MainTabs: View {
    let name: String
    let reset: () -> Void
    @State private var selection: MainTab = .today
    @State private var showingCheckIn = false
    @State private var roundMode: RoundMode = .race

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                TabView(selection: $selection) {
                    Tab("Today", systemImage: "sun.max.fill", value: MainTab.today) {
                        HomeView(name: name, checkIn: openCheckIn, openChat: openChat)
                    }
                    Tab("Round", systemImage: "flag.checkered", value: MainTab.round) {
                        RoundView(checkIn: openCheckIn, mode: $roundMode)
                    }
                    Tab("You", systemImage: "person.crop.circle.fill", value: MainTab.you) {
                        ProfileView(name: name, reset: reset)
                    }
                }
                .tabViewBottomAccessory {
                    CheckInButton(action: openCheckIn)
                }
            } else {
                TabView(selection: $selection) {
                    HomeView(name: name, checkIn: openCheckIn, openChat: openChat)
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

    private func openChat() {
        roundMode = .chat
        selection = .round
    }
}
