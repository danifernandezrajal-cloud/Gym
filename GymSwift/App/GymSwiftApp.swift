import SwiftUI

@main
struct GymSwiftApp: App {
    @AppStorage("gym_swift_demo_name") private var demoName = ""

    init() {
        if ProcessInfo.processInfo.arguments.contains("-reset-demo-for-ui-tests") {
            UserDefaults.standard.removeObject(forKey: "gym_swift_demo_name")
        }
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if demoName.isEmpty {
                    OnboardingFlow(demoName: $demoName)
                } else {
                    MainTabs(name: demoName) { demoName = "" }
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}

private enum MainTab: Hashable {
    case home, challenge, you
}

private struct MainTabs: View {
    let name: String
    let reset: () -> Void
    @State private var selection: MainTab = .home

    var body: some View {
        Group {
            if #available(iOS 26.0, *) {
                TabView(selection: $selection) {
                    Tab("Home", systemImage: "house.fill", value: MainTab.home) { HomeView(name: name) }
                    Tab("Challenge", systemImage: "person.3.fill", value: MainTab.challenge) { ChallengeView() }
                    Tab("You", systemImage: "person.crop.circle.fill", value: MainTab.you) {
                        ProfileView(name: name, reset: reset)
                    }
                }
            } else {
                TabView(selection: $selection) {
                    HomeView(name: name)
                        .tabItem { Label("Home", systemImage: "house.fill") }
                        .tag(MainTab.home)
                    ChallengeView()
                        .tabItem { Label("Challenge", systemImage: "person.3.fill") }
                        .tag(MainTab.challenge)
                    ProfileView(name: name, reset: reset)
                        .tabItem { Label("You", systemImage: "person.crop.circle.fill") }
                        .tag(MainTab.you)
                }
                .toolbarBackground(GymPalette.background, for: .tabBar)
                .toolbarBackground(.visible, for: .tabBar)
            }
        }
        .tint(GymPalette.green)
        .sensoryFeedback(.selection, trigger: selection)
    }
}
