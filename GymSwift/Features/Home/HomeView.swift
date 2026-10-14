import SwiftUI

struct HomeView: View {
    let name: String
    @State private var notice: PreviewNotice?
    private let challenge = DemoChallenge.madrid

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("SHOW UP. TOGETHER.")
                                .font(.system(size: 11, weight: .heavy))
                                .tracking(2.2)
                                .foregroundStyle(GymPalette.green)
                            Text("Hey, \(name).")
                                .font(.largeTitle.bold())
                                .foregroundStyle(.white)
                        }
                        Spacer()
                        PersonAvatar(name: name)
                    }

                    DemoBadge()

                    HStack {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("YOUR CHALLENGE").font(.caption.bold()).tracking(1.1).foregroundStyle(GymPalette.muted)
                            Text(challenge.name).font(.title2.bold()).foregroundStyle(.white)
                            Text("Week \(challenge.currentWeek) of \(challenge.durationWeeks)  ·  4 days left")
                                .font(.subheadline)
                                .foregroundStyle(GymPalette.muted)
                        }
                        Spacer()
                    }
                    .padding(18)
                    .gymGlass(in: RoundedRectangle(cornerRadius: 22))
                    .accessibilityElement(children: .combine)

                    GymCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("YOUR WEEK").font(.caption.bold()).tracking(1.3).foregroundStyle(GymPalette.muted)
                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                Text("3 / 4").font(.system(size: 40, weight: .heavy, design: .rounded)).foregroundStyle(.white)
                                Text("visits").font(.title3).foregroundStyle(GymPalette.muted)
                            }
                            ProgressPips(completed: 3, target: challenge.weeklyTarget)
                            Label("2 week commitment streak", systemImage: "flame.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(GymPalette.amber)
                        }
                    }
                    PrimaryAction(title: "Check in", symbol: "camera.fill") { notice = .checkIn }

                    GymCard {
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: "trophy.fill")
                                .font(.title3)
                                .foregroundStyle(GymPalette.amber)
                            VStack(alignment: .leading, spacing: 5) {
                                Text("AT STAKE").font(.caption.bold()).tracking(1.3).foregroundStyle(GymPalette.muted)
                                Text(challenge.stake).font(.headline).foregroundStyle(.white)
                                Text("Social commitment only · no money handled")
                                    .font(.caption)
                                    .foregroundStyle(GymPalette.muted)
                            }
                        }
                    }

                    Text("THE CREW")
                        .font(.caption.bold())
                        .tracking(1.8)
                        .foregroundStyle(GymPalette.muted)
                        .padding(.top, 8)
                    ForEach(challenge.posts) { post in
                        postCard(post)
                    }

                    GymCard {
                        HStack(spacing: 14) {
                            PersonAvatar(name: "Santi")
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Santi needs 3 more visits")
                                    .font(.subheadline.bold())
                                    .foregroundStyle(.white)
                                Text("4 days remaining")
                                    .font(.caption)
                                    .foregroundStyle(GymPalette.muted)
                            }
                        }
                        GlassAction(title: "Nudge", symbol: "hand.raised.fill") { notice = .nudge }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 20)
                .padding(.bottom, 30)
            }
        }
        .alert(item: $notice) { item in
            switch item {
            case .checkIn:
                Alert(title: Text("Check-ins aren't live yet"),
                      message: Text("This is a preview. No photo will be saved or published."),
                      dismissButton: .default(Text("Got it")))
            case .nudge:
                Alert(title: Text("Nudges aren't live yet"),
                      message: Text("No notification has been sent."),
                      dismissButton: .default(Text("Got it")))
            }
        }
    }

    private func postCard(_ post: DemoPost) -> some View {
        GymCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    PersonAvatar(name: post.person)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(post.person) completed visit \(post.visit)")
                            .font(.subheadline.bold())
                            .foregroundStyle(.white)
                        Text(post.time).font(.caption).foregroundStyle(GymPalette.muted)
                    }
                }
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(LinearGradient(colors: [GymPalette.raised, GymPalette.background],
                                             startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image(systemName: "figure.strengthtraining.traditional")
                        .font(.system(size: 64, weight: .ultraLight))
                        .foregroundStyle(GymPalette.green.opacity(0.45))
                    Text("SAMPLE PHOTO PLACEHOLDER")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(2)
                        .foregroundStyle(GymPalette.muted)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, 18)
                }
                .frame(height: 205)
                Text(post.caption).font(.subheadline).foregroundStyle(.white)
                Text(post.reactions).font(.caption.weight(.medium)).foregroundStyle(GymPalette.green)
            }
        }
    }
}

private enum PreviewNotice: String, Identifiable {
    case checkIn, nudge
    var id: String { rawValue }
}
