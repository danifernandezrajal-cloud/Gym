import SwiftUI

/// A finished real round, as the server worked it out: who won, the final table, and the rematch.
struct ResultView: View {
    let challenge: DemoChallenge
    let result: DemoResult
    @EnvironmentObject private var account: Account
    @State private var stake = ""
    @State private var joining = false
    @State private var sending = false
    @State private var problem: String?
    /// The last result that got confetti on this iPhone, so it bursts once, not every visit.
    @AppStorage("gym_swift_celebrated_result") private var celebrated = ""
    @State private var celebrating = false

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(spacing: 14) {
                HStack(spacing: -16) {
                    ForEach(result.winners) { winner in
                        PersonAvatar(name: winner.name, size: 110, isMe: winner.isMe, photoPath: winner.avatarPath)
                            .padding(5)
                            .background(GymPalette.background, in: Circle())
                            .overlay(Circle().strokeBorder(GymPalette.gold, lineWidth: 3))
                    }
                }
                Text(result.headline)
                    .font(BrandType.display(38))
                    .tracking(-1)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(GymPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(challenge.stake)
                    .font(.headline)
                    .foregroundStyle(GymPalette.muted)
            }
            .frame(maxWidth: .infinity)

            GymCard {
                VStack(spacing: 0) {
                    ForEach(Array(result.rows.enumerated()), id: \.element.id) { index, row in
                        HStack(spacing: 12) {
                            PersonAvatar(name: row.member.name, size: 36, isMe: row.member.isMe, photoPath: row.member.avatarPath)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.member.isMe ? "You" : row.member.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(GymPalette.ink)
                                if row.won || row.pays {
                                    Text(row.won ? "Winner" : "Last place")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(row.won ? GymPalette.gold : GymPalette.accent)
                                }
                            }
                            Spacer()
                            Text("\(row.visits)/\(result.goal)")
                                .font(BrandType.title(17))
                                .foregroundStyle(GymPalette.ink)
                        }
                        .padding(.vertical, 10)
                        .overlay(alignment: .top) {
                            if index > 0 { Rectangle().fill(GymPalette.line).frame(height: 1) }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            rematch
        }
        .overlay(alignment: .top) {
            if celebrating { Confetti() }
        }
        .onAppear {
            guard celebrated != challenge.id else { return }
            celebrated = challenge.id
            celebrating = true
        }
        .sheet(isPresented: $joining) {
            JoinChallengeView(account: account, code: challenge.rematchCode ?? "") { joining = false }
        }
        .alert("That didn't work", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }

    @ViewBuilder
    private var rematch: some View {
        if let code = challenge.rematchCode {
            if DemoChallenge.upcoming.contains(where: { $0.code == code }) {
                Label("You're in the rematch", systemImage: "checkmark.circle.fill")
                    .font(.headline)
                    .foregroundStyle(GymPalette.ink)
                    .frame(maxWidth: .infinity)
            } else {
                PrimaryAction(title: "Join the rematch", symbol: "arrow.triangle.2.circlepath") { joining = true }
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Same crew, new stake")
                TextField("What's on the line?", text: $stake)
                    .submitLabel(.done)
                    .foregroundStyle(GymPalette.ink)
                    .padding(15)
                    .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(GymPalette.line))
                    .accessibilityLabel("Rematch stake")
                    .onChange(of: stake) { _, text in
                        if text.count > 120 { stake = String(text.prefix(120)) }
                    }
                PrimaryAction(title: "Start a rematch", symbol: "arrow.triangle.2.circlepath",
                              enabled: !sending && !stake.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                    sending = true
                    Task {
                        do { try await account.rematch(challenge, stake: stake) } catch { problem = BackendMessage.text(for: error) }
                        sending = false
                    }
                }
            }
            .onAppear { if stake.isEmpty { stake = challenge.stake } }
        }
    }
}
