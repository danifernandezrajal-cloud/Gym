import SwiftUI

/// What the winner gets and what last place owes, in the crew's own words. One of them is enough.
struct StakeFields: View {
    @Binding var winner: String
    @Binding var loser: String

    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            StakeField(title: "👑 Winner…", label: "What the winner gets", text: $winner,
                       ideas: ["Picks the plan", "Picks the next stake", "Doesn't pay"])
            StakeField(title: "🔴 Last place…", label: "What last place does", text: $loser,
                       ideas: ["Buys the winner dinner", "Buys everyone dinner", "Buys the coffees", "Does a dare"])
        }
    }
}

private struct StakeField: View {
    let title: String
    let label: String
    @Binding var text: String
    /// Starting points: tapping one fills the field, and it can still be changed.
    let ideas: [String]
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(BrandType.title(18))
                .foregroundStyle(GymPalette.ink)
            TextField("Write your own", text: $text)
                .submitLabel(.done)
                .focused($focused)
                .onSubmit { focused = false }
                .foregroundStyle(GymPalette.ink)
                .padding(16)
                .shadSurface()
                .accessibilityLabel(label)
                .onChange(of: text) { _, new in
                    if new.count > 120 { text = String(new.prefix(120)) }
                }
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(ideas, id: \.self) { idea in
                        Button(idea) {
                            text = idea
                            focused = false
                        }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(GymPalette.ink)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(GymPalette.raised, in: Capsule())
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
        }
    }
}
