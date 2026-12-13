import SwiftUI

private enum ChallengeSection: String, CaseIterable, Identifiable {
    case leaderboard = "Leaderboard"
    case thisWeek = "This Week"
    case rules = "Rules"
    case history = "History"
    var id: String { rawValue }
}

struct ChallengeView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                GymBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        BrandWordmark()
                        DemoBadge()
                        Text("Your challenges")
                            .font(BrandType.title(34))
                            .foregroundStyle(.white)
                        Text("Choose a crew to see its progress and rules. These are sample challenges.")
                            .font(.subheadline)
                            .foregroundStyle(GymPalette.muted)
                        ForEach(DemoChallenge.all) { challenge in
                            NavigationLink(value: challenge.id) {
                                GymCard {
                                    HStack(spacing: 14) {
                                        Image(systemName: "person.3.fill")
                                            .font(.title3)
                                            .foregroundStyle(GymPalette.green)
                                        VStack(alignment: .leading, spacing: 7) {
                                            Text(challenge.name)
                                                .font(BrandType.title(19))
                                                .foregroundStyle(.white)
                                                .fixedSize(horizontal: false, vertical: true)
                                            Text("Week \(challenge.currentWeek) of \(challenge.durationWeeks) · \(challenge.weeklyTarget) visits/week")
                                                .font(.subheadline)
                                                .foregroundStyle(GymPalette.muted)
                                            Text(challenge.stake)
                                                .font(.caption)
                                                .foregroundStyle(GymPalette.amber)
                                        }
                                        Spacer(minLength: 0)
                                        Image(systemName: "chevron.right")
                                            .foregroundStyle(GymPalette.muted)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Open \(challenge.name)")
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 20)
                }
            }
            .navigationDestination(for: String.self) { id in
                if let challenge = DemoChallenge.all.first(where: { $0.id == id }) {
                    ChallengeDetailView(challenge: challenge)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

private struct ChallengeDetailView: View {
    @State private var section: ChallengeSection = .leaderboard
    @State private var showingMonthlyLoop = false
    let challenge: DemoChallenge

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Button {
                        dismiss()
                    } label: {
                        Label("All challenges", systemImage: "chevron.left")
                            .font(.subheadline.bold())
                            .foregroundStyle(GymPalette.green)
                            .frame(minHeight: 44)
                    }
                    DemoBadge()
                    Text(challenge.name)
                        .font(BrandType.title(34))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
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
                            ProgressView(value: Double(challenge.currentWeek), total: Double(challenge.durationWeeks))
                                .tint(GymPalette.green)
                                .accessibilityLabel("Week \(challenge.currentWeek) of \(challenge.durationWeeks)")
                            Text("Team completion  ·  \(teamCompletion)% in this sample")
                                .font(.caption)
                                .foregroundStyle(GymPalette.muted)
                        }
                    }

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                        ForEach(ChallengeSection.allCases) { item in
                            Button {
                                section = item
                            } label: {
                                Text(item.rawValue)
                                    .font(BrandType.title(15))
                                    .foregroundStyle(section == item ? GymPalette.green : GymPalette.muted)
                                    .frame(maxWidth: .infinity)
                                    .frame(minHeight: 48)
                                    .background(section == item ? GymPalette.green.opacity(0.12) : GymPalette.surface,
                                                in: RoundedRectangle(cornerRadius: 13))
                                    .overlay(RoundedRectangle(cornerRadius: 13)
                                        .strokeBorder(section == item ? GymPalette.green.opacity(0.6) : GymPalette.line))
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(section == item ? .isSelected : [])
                        }
                    }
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
        .sheet(isPresented: $showingMonthlyLoop) {
            MonthlyLoopPreview()
        }
    }

    @Environment(\.dismiss) private var dismiss

    private var teamCompletion: Int {
        GymRules.completionPercent(
            verified: challenge.members.reduce(0) { $0 + $1.verifiedTotal },
            target: challenge.weeklyTarget * challenge.members.count,
            weeks: challenge.currentWeek
        )
    }

    private var leaderboard: some View {
        let members = GymRules.ranked(challenge.members, target: challenge.weeklyTarget, weeks: challenge.currentWeek)
        return VStack(spacing: 12) {
            if let leader = members.first {
                GymCard {
                    HStack(spacing: 14) {
                        Image(systemName: "crown.fill")
                            .font(.title2)
                            .foregroundStyle(GymPalette.amber)
                            .frame(width: 48, height: 48)
                            .background(GymPalette.amber.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("PACESETTER · SAMPLE")
                                .font(BrandType.title(10))
                                .tracking(1.1)
                                .foregroundStyle(GymPalette.amber)
                            Text(leader.name)
                                .font(BrandType.title(24))
                                .foregroundStyle(.white)
                            Text("\(leader.verifiedTotal) sample visits")
                                .font(.caption)
                                .foregroundStyle(GymPalette.muted)
                        }
                        Spacer(minLength: 4)
                        Text("\(leader.rate(target: challenge.weeklyTarget, weeks: challenge.currentWeek))%")
                            .font(BrandType.display(27).monospacedDigit())
                            .foregroundStyle(GymPalette.green)
                            .minimumScaleFactor(0.75)
                    }
                }
            }
            GymCard {
                VStack(spacing: 0) {
                    ForEach(members.indices, id: \.self) { index in
                        let member = members[index]
                        HStack(spacing: 10) {
                            Text(String(format: "%02d", index + 1))
                                .font(BrandType.title(15).monospacedDigit())
                                .foregroundStyle(index == 0 ? GymPalette.amber : GymPalette.muted)
                                .frame(width: 27, alignment: .leading)
                            PersonAvatar(name: member.name, size: 36)
                            Text(member.name)
                                .font(BrandType.title(15))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                            Spacer(minLength: 2)
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(member.rate(target: challenge.weeklyTarget, weeks: challenge.currentWeek))%")
                                    .font(BrandType.title(17).monospacedDigit())
                                    .foregroundStyle(index == 0 ? GymPalette.green : .white)
                                Text("\(member.verifiedTotal)/\(challenge.weeklyTarget * challenge.currentWeek) visits")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(GymPalette.muted)
                            }
                        }
                        .accessibilityElement(children: .combine)
                        .padding(.vertical, 11)
                        if index < members.count - 1 { Divider().overlay(GymPalette.line) }
                    }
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
                rule("\(challenge.weeklyTarget) visits each week", symbol: "calendar")
                rule("\(challenge.durationWeeks) full weeks", symbol: "clock")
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
        VStack(spacing: 18) {
            GymCard {
                VStack(alignment: .leading, spacing: 12) {
                    Text("PREVIOUS WEEKS")
                        .font(.caption.bold())
                        .tracking(1.3)
                        .foregroundStyle(GymPalette.muted)
                    Text("Week \(max(1, challenge.currentWeek - 1))  ·  sample recap")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("The team kept showing up. Weekly recaps and transparent joker usage will live here when the challenge backend is ready.")
                        .font(.subheadline)
                        .foregroundStyle(GymPalette.muted)
                }
            }
            if challenge.id == DemoChallenge.madrid.id {
                GymCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("ONE MONTH. THEN A REMATCH.", systemImage: "arrow.triangle.2.circlepath")
                            .font(.headline)
                            .foregroundStyle(GymPalette.amber)
                    Text("A round ends with a recap, a rivalry to remember, and a new social stake to choose together.")
                            .font(.subheadline)
                            .foregroundStyle(GymPalette.muted)
                        GlassAction(title: "Explore monthly rematch", symbol: "arrow.right") {
                            showingMonthlyLoop = true
                        }
                    }
                }
            }
        }
    }
}

private struct MonthlyLoopPreview: View {
    @Environment(\.dismiss) private var dismiss
    @FocusState private var stakeFocused: Bool
    @State private var nextStake = ""
    @State private var showingNotice = false
    private let round = DemoMonthlyRound.october

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        DemoBadge()
                        Spacer()
                        Button("Close", systemImage: "xmark") { dismiss() }
                            .labelStyle(.iconOnly)
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .gymGlass(in: Circle())
                            .accessibilityLabel("Close monthly preview")
                    }
                    Text("The next round starts here.")
                        .font(BrandType.title(33))
                        .foregroundStyle(.white)
                    Text("An illustrative end-of-month recap. Madrid Grind is a four-week sample round.")
                        .font(.subheadline)
                        .foregroundStyle(GymPalette.muted)

                    GymCard {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text("\(round.month.uppercased()) · SAMPLE FINAL")
                                    .font(.caption.bold())
                                    .tracking(1.3)
                                    .foregroundStyle(GymPalette.muted)
                                Spacer()
                                Image(systemName: "trophy.fill")
                                    .foregroundStyle(GymPalette.amber)
                            }
                            VStack(spacing: 7) {
                                Image(systemName: "crown.fill")
                                    .font(.system(size: 38))
                                    .foregroundStyle(GymPalette.amber)
                                Text("\(round.winner) wins \(round.month)!")
                                    .font(.title2.bold())
                                    .foregroundStyle(.white)
                                Text("\(round.verifiedVisits)/\(round.targetVisits) sample photo check-ins")
                                    .font(.subheadline)
                                    .foregroundStyle(GymPalette.muted)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            VStack(alignment: .leading, spacing: 7) {
                                Text("THE SOCIAL STAKE")
                                    .font(.caption.bold())
                                    .tracking(1.3)
                                    .foregroundStyle(GymPalette.muted)
                                Text(round.consequence)
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                Text("November is your chance for revenge.")
                                    .font(.subheadline)
                                    .foregroundStyle(GymPalette.muted)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(GymPalette.background, in: RoundedRectangle(cornerRadius: 14))
                        }
                    }

                    GymCard {
                        VStack(alignment: .leading, spacing: 14) {
                            Text("THE RIVALRY · SAMPLE HISTORY")
                                .font(.caption.bold())
                                .tracking(1.3)
                                .foregroundStyle(GymPalette.muted)
                            HStack {
                                Text("October")
                                Spacer()
                                Text("Willy · 12/12")
                            }
                            HStack {
                                Text("September")
                                Spacer()
                                Text("\(DemoMonthlyRound.september.winner) · 11/12")
                            }
                            .foregroundStyle(GymPalette.muted)
                            Divider().overlay(GymPalette.line)
                            Text("Willy 12 · Dani 11 sample visits as round winners · 1 title each")
                                .font(.caption)
                                .foregroundStyle(GymPalette.green)
                        }
                        .font(.subheadline)
                        .foregroundStyle(.white)
                    }

                    GymCard {
                        VStack(alignment: .leading, spacing: 13) {
                            Text("FINAL STRETCH · SAMPLE")
                                .font(.caption.bold())
                                .tracking(1.3)
                                .foregroundStyle(GymPalette.amber)
                            Text("3 days to the finish line")
                                .font(.headline)
                                .foregroundStyle(.white)
                            Text("The end-of-round countdown would appear while a monthly challenge is active. This is not a live timer.")
                                .font(.subheadline)
                                .foregroundStyle(GymPalette.muted)
                        }
                    }

                    GymCard {
                        VStack(alignment: .leading, spacing: 13) {
                            Text("PROPOSE NOVEMBER")
                                .font(.caption.bold())
                                .tracking(1.3)
                                .foregroundStyle(GymPalette.green)
                            Text("Same crew, new promise.")
                                .font(.title3.bold())
                                .foregroundStyle(.white)
                            Text("Pick a different social reward or forfeit for the rematch. Everyone would review the new rules before joining.")
                                .font(.subheadline)
                                .foregroundStyle(GymPalette.muted)
                            TextField("e.g. Winner picks the next group outing", text: $nextStake)
                                .submitLabel(.done)
                                .focused($stakeFocused)
                                .onSubmit { stakeFocused = false }
                                .padding(15)
                                .foregroundStyle(.white)
                                .background(GymPalette.background, in: RoundedRectangle(cornerRadius: 14))
                                .accessibilityLabel("Next round social stake")
                                .onChange(of: nextStake) { _, text in
                                    if text.count > 120 { nextStake = String(text.prefix(120)) }
                                }
                            PrimaryAction(title: "Preview November's rematch", symbol: "arrow.right",
                                          enabled: !nextStake.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                                stakeFocused = false
                                showingNotice = true
                            }
                            Text("Preview only · no proposal is saved, sent or accepted.")
                                .font(.caption)
                                .foregroundStyle(GymPalette.muted)
                        }
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 24)
            }
        }
        .alert("Rematch preview only", isPresented: $showingNotice) {
            Button("Got it", role: .cancel) {}
        } message: {
            Text("Your proposed stake: \(nextStake.trimmingCharacters(in: .whitespacesAndNewlines)). No challenge was created and nobody was invited.")
        }
    }
}
