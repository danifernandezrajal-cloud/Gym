import SwiftUI

private enum SetupStep: Int, CaseIterable {
    case frequency, duration, stakes, review
}

struct ChallengeSetupPreview: View {
    let onExplore: () -> Void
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

                Text("PREVIEW SETUP  ·  \(step.rawValue + 1) / 4")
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

                PrimaryAction(title: step == .review ? "Explore Madrid Grind sample" : "Continue",
                              symbol: "arrow.right",
                              enabled: step == .stakes ? !draft.stake.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                  : step != .review || draft.isValid) {
                    if step == .review { onExplore() }
                    else { move(1) }
                }
                if step == .review {
                    Text("Preview only · this challenge will not be created or shared")
                        .font(.caption)
                        .foregroundStyle(GymPalette.muted)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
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
            title("How often will you show up?", subtitle: "For this sample, one gym visit is one photo check-in. No exercise logs.")
            ForEach([3, 4, 5, 6], id: \.self) { amount in
                option("\(amount) times per week", selected: draft.weeklyTarget == amount) {
                    draft.weeklyTarget = amount
                }
            }
        }
    }

    private var duration: some View {
        VStack(alignment: .leading, spacing: 14) {
            title("How long is the challenge?", subtitle: "Start with a four-week round, or preview a longer commitment.")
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
                    rule("At least 90% verified completion", "checkmark.seal")
                    rule("2 jokers per person", "shield")
                    rule("In-app photo proof", "camera")
                    if !draft.stake.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        rule("\(draft.stakeKind.rawValue): \(draft.stake)", "trophy")
                    }
                }
            }
            Text("These are example rules. No friend has accepted them.")
                .font(.caption)
                .foregroundStyle(GymPalette.muted)
        }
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
