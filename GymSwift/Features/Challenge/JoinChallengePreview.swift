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
                            .foregroundStyle(.white)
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
                            .foregroundStyle(.white)
                        Text("See the group's rules before you join.")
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
                                Text("Enter the code your friend shared. Try MADRID24.")
                                    .font(.subheadline)
                                    .foregroundStyle(GymPalette.muted)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 26)
                }
                .scrollIndicators(.hidden)
                PrimaryAction(title: "Join Madrid Grind", symbol: "arrow.right", enabled: matchesSample) {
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
                Text("INVITATION")
                    .font(.caption.bold())
                    .tracking(1.3)
                    .foregroundStyle(GymPalette.green)
                Text("Madrid Grind")
                    .font(.title2.bold())
                    .foregroundStyle(.white)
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
            .foregroundStyle(.white)
        }
    }
}
