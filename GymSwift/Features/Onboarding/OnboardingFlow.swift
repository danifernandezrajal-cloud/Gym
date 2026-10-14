import SwiftUI

private enum WelcomeStage: Int, CaseIterable {
    case intro, profile, choice
}

private enum DemoPath: String, Identifiable {
    case create, join
    var id: String { rawValue }
}

struct OnboardingFlow: View {
    @Binding var demoName: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var nameFocused: Bool
    @State private var stage: WelcomeStage = .intro
    @State private var name = ""
    @State private var selectedPath: DemoPath?
    @State private var previewSheet: DemoPath?

    private var validName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ZStack {
            GymBackground()
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    if stage != .intro {
                        Button {
                            nameFocused = false
                            move(to: WelcomeStage(rawValue: stage.rawValue - 1) ?? .intro)
                        } label: {
                            Image(systemName: "arrow.left")
                                .font(.headline)
                                .foregroundStyle(.white)
                                .frame(width: 48, height: 48)
                                .gymGlass(in: Circle())
                        }
                        .accessibilityLabel("Go back")
                    }
                    Spacer()
                    DemoBadge()
                }

                HStack(spacing: 6) {
                    ForEach(WelcomeStage.allCases, id: \.rawValue) { item in
                        Capsule()
                            .fill(item.rawValue <= stage.rawValue ? GymPalette.green : GymPalette.line)
                            .frame(height: 4)
                    }
                }
                .accessibilityLabel("Step \(stage.rawValue + 1) of 3")

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        switch stage {
                        case .intro: intro
                        case .profile: profile
                        case .choice: choice
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 20)
                    .padding(.bottom, 30)
                }
                .scrollIndicators(.hidden)

                footer
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 12)
        }
        .preferredColorScheme(.dark)
        .sensoryFeedback(.selection, trigger: stage)
        .sensoryFeedback(.selection, trigger: selectedPath)
        .sheet(item: $previewSheet) { path in
            switch path {
            case .create:
                ChallengeSetupPreview {
                    previewSheet = nil
                    demoName = validName
                }
            case .join:
                JoinChallengePreview {
                    previewSheet = nil
                    demoName = validName
                }
            }
        }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 22) {
            ZStack {
                RoundedRectangle(cornerRadius: 34)
                    .fill(LinearGradient(colors: [GymPalette.raised, GymPalette.background],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                Circle()
                    .strokeBorder(GymPalette.green.opacity(0.18), lineWidth: 2)
                    .frame(width: 200, height: 200)
                Circle()
                    .strokeBorder(GymPalette.green.opacity(0.40), lineWidth: 2)
                    .frame(width: 156, height: 156)
                Image(systemName: "figure.walk.motion")
                    .font(.system(size: 82, weight: .ultraLight))
                    .foregroundStyle(GymPalette.green)
                Text("GYM  /  TOGETHER")
                    .font(.system(size: 10, weight: .heavy, design: .rounded))
                    .tracking(3)
                    .foregroundStyle(GymPalette.muted)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 25)
            }
            .frame(height: 290)
            .accessibilityHidden(true)

            Text("Show up.\nTogether.")
                .font(.system(size: 48, weight: .heavy, design: .rounded))
                .tracking(-2)
                .foregroundStyle(.white)
                .minimumScaleFactor(0.75)
                .fixedSize(horizontal: false, vertical: true)
            Text("Gym accountability with your friends. Make a commitment, prove you came, and put something on the line.")
                .font(.body)
                .foregroundStyle(GymPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var profile: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("What should your\ncrew call you?")
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Text("A quick name is all you need for this preview. No account is created.")
                .font(.body)
                .foregroundStyle(GymPalette.muted)
            PersonAvatar(name: validName.isEmpty ? "?" : validName, size: 100)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
            TextField("Your name", text: $name)
                .textContentType(.nickname)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .focused($nameFocused)
                .font(.title3)
                .padding(18)
                .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(GymPalette.line))
                .accessibilityLabel("Your name")
                .onChange(of: name) { _, newValue in
                    if newValue.count > 30 { name = String(newValue.prefix(30)) }
                }
        }
    }

    private var choice: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Start with\nyour people.")
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            Text("The real challenge flows require an account. Explore a sample group without publishing anything.")
                .font(.body)
                .foregroundStyle(GymPalette.muted)
            pathCard(.create, symbol: "person.2.fill", title: "Create a challenge",
                     subtitle: "Set the commitment and invite your friends.")
            pathCard(.join, symbol: "number", title: "Join a challenge",
                     subtitle: "See the rules before you accept an invite.")
            Text("Preview only · no invite or commitment will be created")
                .font(.caption)
                .foregroundStyle(GymPalette.muted)
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
        }
    }

    private func pathCard(_ path: DemoPath, symbol: String, title: String, subtitle: String) -> some View {
        Button { selectedPath = path } label: {
            GymCard {
                HStack(spacing: 16) {
                    Image(systemName: symbol)
                        .font(.title2)
                        .foregroundStyle(GymPalette.green)
                        .frame(width: 45, height: 45)
                        .gymGlass(in: Circle())
                    VStack(alignment: .leading, spacing: 5) {
                        Text(title).font(.headline).foregroundStyle(.white)
                        Text(subtitle).font(.subheadline).foregroundStyle(GymPalette.muted)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.up.right")
                        .font(.caption.bold())
                        .foregroundStyle(GymPalette.green)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 22)
                .strokeBorder(selectedPath == path ? GymPalette.green.opacity(0.75) : .clear))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title), preview")
    }

    private var footer: some View {
        VStack(spacing: 12) {
            switch stage {
            case .intro:
                PrimaryAction(title: "Get started", symbol: "arrow.right") { move(to: .profile) }
            case .profile:
                PrimaryAction(title: "Continue", symbol: "arrow.right", enabled: !validName.isEmpty) {
                    nameFocused = false
                    move(to: .choice)
                }
            case .choice:
                PrimaryAction(title: selectedPath == nil ? "Choose a path" : selectedPath == .create ? "Preview challenge setup" : "Preview invitation",
                              symbol: "arrow.right", enabled: selectedPath != nil) {
                    previewSheet = selectedPath
                }
            }
        }
    }

    private func move(to next: WelcomeStage) {
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.28)) { stage = next }
    }
}
