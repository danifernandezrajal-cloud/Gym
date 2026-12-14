import SwiftUI

/// "You": the person's standing with their friends: rounds won, stakes paid, rivalries.
struct ProfileView: View {
    let name: String
    let reset: () -> Void
    @State private var confirmReset = false

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    BrandWordmark(height: 30)
                    VStack(spacing: 12) {
                        ProfilePhotoPicker(name: name, size: 92)
                        Text(name)
                            .font(BrandType.display(32))
                            .foregroundStyle(GymPalette.ink)
                        Text("\(DemoChallenge.all.count) active challenges")
                            .font(.subheadline)
                            .foregroundStyle(GymPalette.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)

                    GymCard {
                        HStack(alignment: .top, spacing: 10) {
                            stat("1", label: "Rounds won")
                            stat("0", label: "Stakes paid")
                            stat("2", label: "Weeks in a row")
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Trophy case")
                        GymCard {
                            HStack(spacing: 14) {
                                Image(systemName: "trophy.fill")
                                    .font(.system(size: 24))
                                    .foregroundStyle(GymPalette.accent)
                                    .frame(width: 52, height: 52)
                                    .background(GymPalette.raised, in: RoundedRectangle(cornerRadius: 14))
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("September round")
                                        .font(.headline)
                                        .foregroundStyle(GymPalette.ink)
                                    Text("Madrid Grind · 11 of 12 visits")
                                        .font(.subheadline)
                                        .foregroundStyle(GymPalette.muted)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "Rivalries")
                        GymCard {
                            HStack(spacing: 12) {
                                PersonAvatar(name: "Willy", size: 40)
                                Text("Willy")
                                    .font(.headline)
                                    .foregroundStyle(GymPalette.ink)
                                Spacer()
                                Text("1 – 1")
                                    .font(BrandType.display(22))
                                    .foregroundStyle(GymPalette.ink)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }

                    GlassAction(title: "Change name", symbol: "arrow.counterclockwise") {
                        confirmReset = true
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 24)
            }
        }
        .confirmationDialog("Remove the name and photo saved on this iPhone?", isPresented: $confirmReset) {
            Button("Remove name and photo", role: .destructive, action: reset)
        } message: {
            Text("You'll go back to the start. No account or challenge is deleted.")
        }
    }

    private func stat(_ value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(BrandType.display(26))
                .foregroundStyle(GymPalette.ink)
            Text(label)
                .font(.caption)
                .foregroundStyle(GymPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
