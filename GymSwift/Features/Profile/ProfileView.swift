import SwiftUI

struct ProfileView: View {
    let name: String
    let reset: () -> Void
    @State private var confirmReset = false

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    BrandWordmark()
                    DemoBadge()
                    VStack(spacing: 12) {
                        PersonAvatar(name: name, size: 92)
                        Text(name).font(BrandType.title(34)).foregroundStyle(.white)
                        Text("The people make the commitment.")
                            .font(.subheadline)
                            .foregroundStyle(GymPalette.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 22)

                    GymCard {
                        VStack(alignment: .leading, spacing: 16) {
                            Text("SAMPLE STATS · NOT YOUR ACCOUNT")
                                .font(.caption.bold())
                                .tracking(1.2)
                                .foregroundStyle(GymPalette.muted)
                            HStack(alignment: .top, spacing: 10) {
                                stat("2", label: "Crews")
                                stat("1", label: "Round title")
                                stat("11", label: "Visits")
                            }
                            Text("A week streak means consecutive weeks meeting the target, not gym visits on consecutive days.")
                                .font(.caption)
                                .foregroundStyle(GymPalette.muted)
                        }
                    }

                    Text("TROPHY CASE")
                        .font(.caption.bold())
                        .tracking(1.6)
                        .foregroundStyle(GymPalette.muted)
                    GymCard {
                        HStack(spacing: 16) {
                            Image(systemName: "trophy.fill")
                                .font(.system(size: 28))
                                .foregroundStyle(GymPalette.amber)
                                .frame(width: 58, height: 58)
                                .gymGlass(in: RoundedRectangle(cornerRadius: 15))
                            VStack(alignment: .leading, spacing: 5) {
                                Text("September round")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                Text("Sample title · 4 weeks")
                                    .font(.subheadline)
                                    .foregroundStyle(GymPalette.muted)
                            }
                        }
                    }

                    GlassAction(title: "Reset local demo", symbol: "arrow.counterclockwise") {
                        confirmReset = true
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 20)
                .padding(.bottom, 30)
            }
        }
        .confirmationDialog("Remove the name saved for this preview?", isPresented: $confirmReset) {
            Button("Reset demo", role: .destructive, action: reset)
        } message: {
            Text("This does not delete a Supabase account or any challenge.")
        }
    }

    private func stat(_ value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(value)
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.8)
            Text(label)
                .font(.caption)
                .foregroundStyle(GymPalette.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
