import SwiftUI

private enum SetupStep: Int, CaseIterable {
    case frequency, duration, stakes, review
}

struct ChallengeSetupPreview: View {
    let onCreate: (ChallengeDraft) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var nameFocused: Bool
    @FocusState private var stakeFocused: Bool
    @State private var step: SetupStep = .frequency
    @State private var draft = ChallengeDraft()

    var body: some View {
        ZStack {
            GymBackground()
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    Button {
                        if step == .frequency { dismiss() }
                        else { move(-1) }
                    } label: {
                        Image(systemName: "arrow.left")
                            .foregroundStyle(GymPalette.ink)
                            .frame(width: 46, height: 46)
                            .gymGlass(in: Circle())
                    }
                    .accessibilityLabel("Go back")
                    Spacer()
                }

                Text("NEW CHALLENGE  ·  \(step.rawValue + 1) / 4")
                    .font(.caption.bold())
                    .tracking(1.5)
                    .foregroundStyle(GymPalette.accent)
                ProgressView(value: Double(step.rawValue + 1), total: 4)
                    .tint(GymPalette.accent)

                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        switch step {
                        case .frequency: frequency
                        case .duration: duration
                        case .stakes: stakes
                        case .review: review
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 16)
                }
                .scrollIndicators(.hidden)

                PrimaryAction(title: step == .review ? "Create challenge" : "Continue",
                              symbol: "arrow.right",
                              enabled: step == .stakes ? !draft.stake.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                  : step != .review || draft.isValid) {
                    if step == .review { onCreate(draft) }
                    else { move(1) }
                }
            }
            .padding(.horizontal, 22)
            .padding(.top, 20)
            .padding(.bottom, 12)
        }
        .sensoryFeedback(.selection, trigger: step)
    }

    private var frequency: some View {
        VStack(alignment: .leading, spacing: 14) {
            title("How often will you show up?", subtitle: "One gym visit is one photo check-in. No exercise logs.")
            ForEach([3, 4, 5, 6], id: \.self) { amount in
                option("\(amount) times per week", selected: draft.weeklyTarget == amount) {
                    draft.weeklyTarget = amount
                }
            }
        }
    }

    private var duration: some View {
        VStack(alignment: .leading, spacing: 14) {
            title("How long is the challenge?", subtitle: "Start with a four-week round, or go for longer.")
            ForEach([4, 6, 8, 12], id: \.self) { weeks in
                option("\(weeks) weeks", selected: draft.durationWeeks == weeks) {
                    draft.durationWeeks = weeks
                }
            }
        }
    }

    private var stakes: some View {
        VStack(alignment: .leading, spacing: 18) {
            title("What's on the line?", subtitle: "A social promise, not a payment. allin never handles money.")
            HStack(spacing: 10) {
                ForEach(StakeKind.allCases) { kind in
                    Button {
                        draft.stakeKind = kind
                    } label: {
                        Text(kind.rawValue)
                            .font(BrandType.title(16))
                            .foregroundStyle(draft.stakeKind == kind ? GymPalette.background : GymPalette.ink)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 48)
                            .background(draft.stakeKind == kind ? GymPalette.accent : GymPalette.surface,
                                        in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(draft.stakeKind == kind ? .isSelected : [])
                }
            }
            .accessibilityLabel("Stake type")
            TextField("Loser buys dinner", text: $draft.stake)
                .submitLabel(.done)
                .focused($stakeFocused)
                .onSubmit { stakeFocused = false }
                .font(.body)
                .padding(18)
                .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 17))
                .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(GymPalette.line))
                .accessibilityLabel("Reward or forfeit description")
                .onChange(of: draft.stake) { _, text in
                    if text.count > 120 { draft.stake = String(text.prefix(120)) }
                }
            Text("Ideas: Loser buys dinner · Winner picks the next trip")
                .font(.caption)
                .foregroundStyle(GymPalette.muted)
        }
    }

    private var review: some View {
        VStack(alignment: .leading, spacing: 17) {
            title("Review your challenge.", subtitle: "Name your group and check the rules before inviting anyone.")
            TextField("Challenge name", text: $draft.name)
                .textInputAutocapitalization(.words)
                .submitLabel(.done)
                .focused($nameFocused)
                .onSubmit { nameFocused = false }
                .font(.title3.bold())
                .padding(18)
                .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 17))
                .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(GymPalette.line))
                .accessibilityLabel("Challenge name")
                .onChange(of: draft.name) { _, text in
                    if text.count > 36 { draft.name = String(text.prefix(36)) }
                }
            GymCard {
                VStack(alignment: .leading, spacing: 15) {
                    rule("\(draft.weeklyTarget) visits per week", "calendar")
                    rule("\(draft.durationWeeks) weeks", "clock")
                    if DemoChallenge.live == nil {
                        rule("At least 90% verified completion", "checkmark.seal")
                        rule("2 jokers per person", "shield")
                    }
                    rule("In-app photo proof", "camera")
                    if !draft.stake.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        rule("\(draft.stakeKind.rawValue): \(draft.stake)", "trophy")
                    }
                }
            }
            Text("Friends see these rules before they join. \(DemoChallenge.live == nil ? "They can't change once the round starts." : "They can't change once you create it.")")
                .font(.caption)
                .foregroundStyle(GymPalette.muted)
            startDay
        }
    }

    private var today: Date { Calendar.current.startOfDay(for: .now) }

    private func day(after days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: today) ?? today
    }

    /// Today, tomorrow or any day up to 60 days ahead. It starts once a friend is in.
    private var startDay: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Starts")
            HStack(spacing: 8) {
                dayChip("Today", day: today)
                dayChip("Tomorrow", day: day(after: 1))
                Spacer(minLength: 0)
                DatePicker("Start day", selection: $draft.startDay, in: today...day(after: 60), displayedComponents: .date)
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .tint(GymPalette.accent)
            }
            Text("Day one waits until a friend is in.")
                .font(.caption)
                .foregroundStyle(GymPalette.muted)
        }
        .onChange(of: draft.startDay) { _, picked in
            let clean = Calendar.current.startOfDay(for: picked)
            if clean != picked { draft.startDay = clean }
        }
        .onAppear {
            if draft.startDay < today { draft.startDay = today }
        }
    }

    private func dayChip(_ label: String, day: Date) -> some View {
        let selected = Calendar.current.isDate(draft.startDay, inSameDayAs: day)
        return Button {
            draft.startDay = day
        } label: {
            Text(label)
                .font(BrandType.title(15))
                .foregroundStyle(selected ? GymPalette.background : GymPalette.ink)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(selected ? GymPalette.ink : GymPalette.surface, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Start \(label.lowercased())")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func title(_ heading: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(heading)
                .font(BrandType.title(34))
                .foregroundStyle(GymPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .font(.body)
                .foregroundStyle(GymPalette.muted)
        }
        .padding(.bottom, 10)
    }

    private func option(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(label).font(.headline).foregroundStyle(GymPalette.ink)
                Spacer()
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selected ? GymPalette.accent : GymPalette.muted)
                    .font(.title3)
            }
            .padding(20)
            .frame(minHeight: 62)
            .background(selected ? GymPalette.accent.opacity(0.14) : GymPalette.surface,
                        in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18)
                .strokeBorder(selected ? GymPalette.accent.opacity(0.70) : GymPalette.line))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func rule(_ label: String, _ symbol: String) -> some View {
        Label(label, systemImage: symbol)
            .font(.subheadline)
            .foregroundStyle(GymPalette.ink)
    }

    private func move(_ amount: Int) {
        nameFocused = false
        stakeFocused = false
        let value = min(max(step.rawValue + amount, 0), SetupStep.allCases.count - 1)
        withAnimation(reduceMotion ? nil : .smooth(duration: 0.28)) {
            step = SetupStep(rawValue: value) ?? .review
        }
    }
}
