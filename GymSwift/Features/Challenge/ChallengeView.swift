import SwiftUI

private enum ChallengeSection: String, CaseIterable, Identifiable {
    case leaderboard = "Leaderboard"
    case thisWeek = "This Week"
    case rules = "Rules"
    case history = "History"
    var id: String { rawValue }
}

struct ChallengeView: View {
    @State private var section: ChallengeSection = .leaderboard
    private let challenge = DemoChallenge.madrid

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    DemoBadge()
                    Text(challenge.name)
                        .font(.largeTitle.bold())
                        .foregroundStyle(.white)
                    Text("Week \(challenge.currentWeek) of \(challenge.durationWeeks)  ·  Your crew's commitment")
                        .font(.subheadline)
                        .foregroundStyle(GymPalette.muted)

                    GymCard {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("AT STAKE")
                                .font(.caption.bold())
                                .tracking(1.5)
                                .foregroundStyle(GymPalette.muted)
                            Label(challenge.stake, systemImage: "trophy.fill")
                                .font(.headline)
                                .foregroundStyle(GymPalette.amber)
                            ProgressView(value: 3, total: 8)
                                .tint(GymPalette.green)
                                .accessibilityLabel("Week 3 of 8")
                            Text("Team completion  ·  81% in this sample")
                                .font(.caption)
                                .foregroundStyle(GymPalette.muted)
                        }
                    }

                    Picker("Challenge details", selection: $section) {
                        ForEach(ChallengeSection.allCases) { item in
                            Text(item.rawValue).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("Challenge details")

                    switch section {
                    case .leaderboard: leaderboard
                    case .thisWeek: thisWeek
                    case .rules: rules
                    case .history: history
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 20)
                .padding(.bottom, 30)
            }
        }
        .sensoryFeedback(.selection, trigger: section)
    }

    private var leaderboard: some View {
        let members = GymRules.ranked(challenge.members)
        return GymCard {
            VStack(spacing: 0) {
                ForEach(members.indices, id: \.self) { index in
                    let member = members[index]
                    HStack(spacing: 12) {
                        Text("\(index + 1)")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(index == 0 ? GymPalette.amber : GymPalette.muted)
                            .frame(width: 22)
                        PersonAvatar(name: member.name, size: 38)
                        Text(member.name).font(.subheadline.bold()).foregroundStyle(.white)
                        Spacer()
                        Text("\(member.verifiedTotal)/12")
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(GymPalette.muted)
                        Text("\(member.rate)%")
                            .font(.subheadline.bold().monospacedDigit())
                            .foregroundStyle(index == 0 ? GymPalette.green : .white)
                            .frame(width: 48, alignment: .trailing)
                    }
                    .padding(.vertical, 11)
                    if index < members.count - 1 { Divider().overlay(GymPalette.line) }
                }
            }
        }
    }

    private var thisWeek: some View {
        GymCard {
            VStack(alignment: .leading, spacing: 20) {
                ForEach(challenge.members) { member in
                    HStack(spacing: 12) {
                        PersonAvatar(name: member.name, size: 38)
                        Text(member.name).font(.subheadline.bold()).foregroundStyle(.white)
                        Spacer()
                        ProgressPips(completed: member.weekCount, target: challenge.weeklyTarget)
                        Text("\(member.weekCount)/\(challenge.weeklyTarget)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(GymPalette.muted)
                    }
                }
            }
        }
    }

    private var rules: some View {
        GymCard {
            VStack(alignment: .leading, spacing: 17) {
                rule("4 visits each week", symbol: "calendar")
                rule("8 full weeks", symbol: "clock")
                rule("90% verified completion required", symbol: "checkmark.seal")
                rule("2 jokers per person", symbol: "shield")
                rule("In-app photo proof", symbol: "camera")
                rule(challenge.stake, symbol: "trophy")
                Text("Rules are sample data. No commitment has been accepted.")
                    .font(.caption)
                    .foregroundStyle(GymPalette.muted)
            }
        }
    }

    private func rule(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.subheadline)
            .foregroundStyle(.white)
            .labelStyle(.titleAndIcon)
    }

    private var history: some View {
        GymCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("PREVIOUS WEEKS")
                    .font(.caption.bold())
                    .tracking(1.3)
                    .foregroundStyle(GymPalette.muted)
                Text("Week 2  ·  sample recap")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text("The team kept showing up. Weekly recaps and transparent joker usage will live here when the challenge backend is ready.")
                    .font(.subheadline)
                    .foregroundStyle(GymPalette.muted)
            }
        }
    }
}
