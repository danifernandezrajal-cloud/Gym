import SwiftUI

private enum ChallengeSection: String, CaseIterable, Identifiable {
    case leaderboard = "Leaderboard"
    case thisWeek = "This Week"
    case rules = "Rules"
    case history = "History"
    var id: String { rawValue }
}

/// "Round": the race of one challenge. Pick a challenge at the top; each friend is a token on
/// a lane moving towards 100% of the target. The last place is marked as in danger with a
/// dashed line, so it reads without relying on colour alone.
enum RoundMode: String, CaseIterable, Identifiable {
    case race = "Race"
    case chat = "Chat"
    var id: String { rawValue }
}

struct RoundView: View {
    let checkIn: () -> Void
    @Binding var mode: RoundMode
    @State private var selectedID = DemoChallenge.all.first?.id ?? ""
    @State private var showingNudgeNotice = false

    private var challenge: DemoChallenge {
        DemoChallenge.all.first { $0.id == selectedID } ?? .madrid
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GymBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Week \(challenge.currentWeek) of \(challenge.durationWeeks) · \(challenge.weeklyTarget) per week")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(GymPalette.muted)
                            Text(mode == .race ? "The race" : "The chat")
                                .font(BrandType.display(36))
                                .tracking(-1)
                                .foregroundStyle(GymPalette.ink)
                        }
                        picker
                        Picker("View", selection: $mode) {
                            ForEach(RoundMode.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        if mode == .chat {
                            ChallengeChat(challenge: challenge)
                        } else {
                            race
                            weekByWeek
                            rulesLink
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
            }
            .navigationDestination(for: String.self) { id in
                if let challenge = DemoChallenge.all.first(where: { $0.id == id }) {
                    ChallengeDetailView(challenge: challenge)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .checkInInset(checkIn)
        }
        .sensoryFeedback(.selection, trigger: selectedID)
        .sensoryFeedback(.selection, trigger: mode)
        .alert("Nudges aren't available yet", isPresented: $showingNudgeNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("No notification was sent.")
        }
    }

    private var rulesLink: some View {
        NavigationLink(value: challenge.id) {
            HStack {
                Text("Rules & history")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "chevron.right")
            }
            .foregroundStyle(GymPalette.ink)
            .padding(16)
            .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(GymPalette.line))
        }
        .accessibilityLabel("Rules and history for \(challenge.name)")
    }

    private var picker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(DemoChallenge.all) { item in
                    let selected = item.id == selectedID
                    Button {
                        selectedID = item.id
                    } label: {
                        Text(item.name)
                            .font(BrandType.title(15))
                            .foregroundStyle(selected ? GymPalette.background : GymPalette.ink)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 44)
                            .background(selected ? GymPalette.ink : Color.clear, in: Capsule())
                            .overlay(Capsule().strokeBorder(selected ? Color.clear : GymPalette.soft, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.name)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .accessibilityLabel("Your challenges")
    }

    private var ranked: [DemoMember] {
        GymRules.ranked(challenge.members, target: challenge.weeklyTarget, weeks: challenge.currentWeek)
    }

    private var race: some View {
        let members = ranked
        return GymCard {
            VStack(alignment: .leading, spacing: 4) {
                SectionHeader(title: challenge.stake, detail: "Goal 100%")
                    .padding(.bottom, 6)
                ForEach(Array(members.enumerated()), id: \.element.id) { index, member in
                    RaceLane(member: member,
                             percent: member.rate(target: challenge.weeklyTarget, weeks: challenge.currentWeek),
                             inDanger: members.count > 1 && index == members.count - 1)
                }
                if let last = members.last, members.count > 1 {
                    let missing = GymRules.remaining(weekCount: last.weekCount, target: challenge.weeklyTarget)
                    HStack(spacing: 10) {
                        Circle()
                            .strokeBorder(GymPalette.accent, style: StrokeStyle(lineWidth: 2, dash: [3, 2]))
                            .frame(width: 14, height: 14)
                        Text("**\(last.isMe ? "You're" : "\(last.name) is")** in the danger zone: \(missing == 1 ? "1 visit" : "\(missing) visits") to go.")
                            .font(.footnote)
                            .foregroundStyle(GymPalette.ink)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        if !last.isMe {
                            Button("Nudge") { showingNudgeNotice = true }
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(GymPalette.ink)
                                .padding(.horizontal, 14)
                                .frame(minHeight: 44)
                                .gymGlass(in: Capsule())
                                .accessibilityLabel("Nudge \(last.name)")
                        }
                    }
                    .padding(.top, 8)
                    .overlay(alignment: .top) { Rectangle().fill(GymPalette.line).frame(height: 1) }
                }
            }
        }
    }

    private var weekByWeek: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Week by week",
                          detail: (1...challenge.durationWeeks).map { "W\($0)" }.joined(separator: " · "))
            ForEach(ranked) { member in
                HStack(spacing: 10) {
                    Text(member.isMe ? "You" : member.name)
                        .font(.footnote.weight(member.isMe ? .bold : .medium))
                        .foregroundStyle(GymPalette.ink)
                        .frame(width: 52, alignment: .leading)
                    HStack(spacing: 6) {
                        ForEach(0..<challenge.durationWeeks, id: \.self) { week in
                            weekCell(week < member.history.count ? member.history[week] : nil)
                        }
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder
    private func weekCell(_ visits: Int?) -> some View {
        let target = challenge.weeklyTarget
        let shape = RoundedRectangle(cornerRadius: 8)
        Group {
            if let visits {
                if visits >= target {
                    Text("\(visits)/\(target)")
                        .foregroundStyle(GymPalette.background)
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .background(GymPalette.ink, in: shape)
                } else {
                    Text("\(visits)/\(target)")
                        .foregroundStyle(visits <= 1 ? GymPalette.accent : GymPalette.muted)
                        .frame(maxWidth: .infinity, minHeight: 30)
                        .overlay(shape.strokeBorder(GymPalette.soft, lineWidth: 1.5))
                }
            } else {
                Color.clear
                    .frame(maxWidth: .infinity, minHeight: 30)
                    .overlay(shape.strokeBorder(GymPalette.soft, style: StrokeStyle(lineWidth: 1.5, dash: [4, 3])))
                    .accessibilityLabel("Not played yet")
            }
        }
        .font(.caption.weight(.semibold))
    }
}

/// A challenge's chat: check-in photos as posts, friends' messages and short game notes.
/// Posting, reacting and replying need the backend, so they say they are not available yet.
struct ChallengeChat: View {
    let challenge: DemoChallenge
    @State private var draft = ""
    @State private var showingNotice = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(challenge.chat) { item in
                switch item.kind {
                case let .checkIn(person, visit, caption, reactions):
                    checkInPost(person: person, visit: visit, caption: caption, reactions: reactions, time: item.time)
                case let .message(person, text):
                    message(person: person, text: text, time: item.time)
                case let .system(text, symbol, alert):
                    systemNote(text: text, symbol: symbol, alert: alert)
                }
            }
            composer
        }
        .alert("Chat isn't available yet", isPresented: $showingNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was posted or sent.")
        }
    }

    private func checkInPost(person: String, visit: String, caption: String,
                             reactions: [DemoReaction], time: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                PersonAvatar(name: person, size: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(person) checked in · \(visit)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(GymPalette.ink)
                    Text(time)
                        .font(.caption)
                        .foregroundStyle(GymPalette.muted)
                }
            }
            RoundedRectangle(cornerRadius: 16)
                .fill(GymPalette.raised)
                .aspectRatio(4 / 3, contentMode: .fit)
                .overlay {
                    Image(systemName: "photo")
                        .font(.system(size: 30))
                        .foregroundStyle(GymPalette.muted)
                }
                .accessibilityLabel("Check-in photo from \(person)")
            Text(caption)
                .font(.subheadline)
                .foregroundStyle(GymPalette.ink)
            HStack(spacing: 8) {
                ForEach(reactions) { reaction in
                    Button {
                        showingNotice = true
                    } label: {
                        Text("\(reaction.emoji) \(reaction.count)")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(GymPalette.ink)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .background(GymPalette.raised, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(reaction.emoji) \(reaction.count)")
                }
                Button {
                    showingNotice = true
                } label: {
                    Image(systemName: "face.smiling")
                        .foregroundStyle(GymPalette.muted)
                        .frame(width: 36, height: 36)
                        .overlay(Circle().strokeBorder(GymPalette.soft))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Add a reaction")
            }
        }
        .padding(14)
        .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(GymPalette.line))
    }

    private func message(person: String, text: String, time: String) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            PersonAvatar(name: person, size: 30)
            VStack(alignment: .leading, spacing: 3) {
                Text(person)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(GymPalette.muted)
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(GymPalette.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(GymPalette.line))
                Text(time)
                    .font(.caption2)
                    .foregroundStyle(GymPalette.muted)
            }
            Spacer(minLength: 40)
        }
        .accessibilityElement(children: .combine)
    }

    private func systemNote(text: String, symbol: String, alert: Bool) -> some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .foregroundStyle(alert ? GymPalette.accent : GymPalette.muted)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .overlay(Capsule().strokeBorder(alert ? GymPalette.accent : GymPalette.soft,
                                            style: StrokeStyle(lineWidth: 1.2, dash: alert ? [4, 3] : [])))
            .frame(maxWidth: .infinity)
    }

    private var composer: some View {
        HStack(spacing: 8) {
            TextField("Message \(challenge.name)", text: $draft)
                .font(.subheadline)
                .foregroundStyle(GymPalette.ink)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(GymPalette.surface, in: Capsule())
                .overlay(Capsule().strokeBorder(GymPalette.line))
                .submitLabel(.send)
                .onSubmit { send() }
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(GymPalette.background)
                    .frame(width: 44, height: 44)
                    .background(draft.trimmingCharacters(in: .whitespaces).isEmpty ? GymPalette.soft : GymPalette.ink,
                                in: Circle())
            }
            .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            .accessibilityLabel("Send message")
        }
        .padding(.top, 4)
    }

    private func send() {
        guard !draft.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        showingNotice = true
    }
}

private struct RaceLane: View {
    let member: DemoMember
    let percent: Int
    let inDanger: Bool

    var body: some View {
        HStack(spacing: 10) {
            Text(member.isMe ? "You" : member.name)
                .font(.footnote.weight(member.isMe ? .bold : .medium))
                .foregroundStyle(GymPalette.ink)
                .frame(width: 48, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            GeometryReader { proxy in
                let width = proxy.size.width
                let progress = CGFloat(min(max(percent, 0), 100)) / 100
                let tokenSize: CGFloat = 34
                let tokenX = min(max(width * progress, tokenSize / 2), width - tokenSize / 2)
                ZStack(alignment: .leading) {
                    Line()
                        .stroke(GymPalette.soft, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1, 5]))
                        .frame(height: 2)
                    Group {
                        if inDanger {
                            Line()
                                .stroke(GymPalette.accent, style: StrokeStyle(lineWidth: 4, lineCap: .round, dash: [6, 4]))
                        } else {
                            Capsule().fill(GymPalette.ink)
                        }
                    }
                    .frame(width: width * progress, height: 4)
                    FinishLine()
                        .frame(width: 3, height: 26)
                        .offset(x: width - 2)
                    token
                        .frame(width: tokenSize, height: tokenSize)
                        .offset(x: tokenX - tokenSize / 2)
                }
                .frame(height: proxy.size.height)
            }
            .frame(height: 40)
            Text(verbatim: "\(percent)%")
                .font(BrandType.title(15))
                .foregroundStyle(inDanger ? GymPalette.accent : GymPalette.ink)
                .frame(width: 44, alignment: .trailing)
        }
        .frame(height: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(member.isMe ? "You" : member.name), \(percent)%\(inDanger ? ", in the danger zone" : "")")
    }

    @ViewBuilder
    private var token: some View {
        let initial = String(member.name.prefix(1)).uppercased()
        if inDanger {
            Text(initial)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(GymPalette.accent)
                .frame(width: 34, height: 34)
                .background(GymPalette.surface, in: Circle())
                .overlay(Circle().strokeBorder(GymPalette.accent, style: StrokeStyle(lineWidth: 2.5, dash: [4, 3])))
        } else {
            Group {
                if member.isMe {
                    MyAvatar(name: member.name, size: 34)
                } else {
                    PersonAvatar(name: member.name, size: 34)
                }
            }
                .overlay(Circle().strokeBorder(GymPalette.surface, lineWidth: 2.5))
        }
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

/// Chequered finish line drawn as alternating ink blocks.
private struct FinishLine: View {
    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<6, id: \.self) { index in
                Rectangle().fill(index.isMultiple(of: 2) ? GymPalette.ink : Color.clear)
            }
        }
        .accessibilityHidden(true)
    }
}

struct ChallengeDetailView: View {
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
                        Label("Back", systemImage: "chevron.left")
                            .font(.subheadline.bold())
                            .foregroundStyle(GymPalette.accent)
                            .frame(minHeight: 44)
                    }
                    Text(challenge.name)
                        .font(BrandType.title(34))
                        .foregroundStyle(GymPalette.ink)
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
                                .foregroundStyle(GymPalette.accent)
                            ProgressView(value: Double(challenge.currentWeek), total: Double(challenge.durationWeeks))
                                .tint(GymPalette.accent)
                                .accessibilityLabel("Week \(challenge.currentWeek) of \(challenge.durationWeeks)")
                            Text("Team completion  ·  \(teamCompletion)%")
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
                                    .foregroundStyle(section == item ? GymPalette.accent : GymPalette.muted)
                                    .frame(maxWidth: .infinity)
                                    .frame(minHeight: 48)
                                    .background(section == item ? GymPalette.accent.opacity(0.12) : GymPalette.surface,
                                                in: RoundedRectangle(cornerRadius: 13))
                                    .overlay(RoundedRectangle(cornerRadius: 13)
                                        .strokeBorder(section == item ? GymPalette.accent.opacity(0.6) : GymPalette.line))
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
                            .foregroundStyle(GymPalette.accent)
                            .frame(width: 48, height: 48)
                            .background(GymPalette.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 13))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("PACESETTER")
                                .font(BrandType.title(10))
                                .tracking(1.1)
                                .foregroundStyle(GymPalette.accent)
                            Text(leader.name)
                                .font(BrandType.title(24))
                                .foregroundStyle(GymPalette.ink)
                            Text("\(leader.verifiedTotal) visits")
                                .font(.caption)
                                .foregroundStyle(GymPalette.muted)
                        }
                        Spacer(minLength: 4)
                        Text("\(leader.rate(target: challenge.weeklyTarget, weeks: challenge.currentWeek))%")
                            .font(BrandType.display(27).monospacedDigit())
                            .foregroundStyle(GymPalette.accent)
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
                                .foregroundStyle(index == 0 ? GymPalette.accent : GymPalette.muted)
                                .frame(width: 27, alignment: .leading)
                            PersonAvatar(name: member.name, size: 36)
                            Text(member.name)
                                .font(BrandType.title(15))
                                .foregroundStyle(GymPalette.ink)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                            Spacer(minLength: 2)
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(member.rate(target: challenge.weeklyTarget, weeks: challenge.currentWeek))%")
                                    .font(BrandType.title(17).monospacedDigit())
                                    .foregroundStyle(index == 0 ? GymPalette.accent : GymPalette.ink)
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
                        Text(member.name).font(.subheadline.bold()).foregroundStyle(GymPalette.ink)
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
            }
        }
    }

    private func rule(_ title: String, symbol: String) -> some View {
        Label(title, systemImage: symbol)
            .font(.subheadline)
            .foregroundStyle(GymPalette.ink)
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
                    Text("Week \(max(1, challenge.currentWeek - 1))  ·  recap")
                        .font(.headline)
                        .foregroundStyle(GymPalette.ink)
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
                            .foregroundStyle(GymPalette.accent)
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
                        Spacer()
                        Button("Close", systemImage: "xmark") { dismiss() }
                            .labelStyle(.iconOnly)
                            .foregroundStyle(GymPalette.ink)
                            .frame(width: 44, height: 44)
                            .gymGlass(in: Circle())
                            .accessibilityLabel("Close monthly preview")
                    }
                    Text("The next round starts here.")
                        .font(BrandType.title(33))
                        .foregroundStyle(GymPalette.ink)
                    Text("An illustrative end-of-month recap..")
                        .font(.subheadline)
                        .foregroundStyle(GymPalette.muted)

                    GymCard {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack {
                                Text("\(round.month.uppercased()) · FINAL")
                                    .font(.caption.bold())
                                    .tracking(1.3)
                                    .foregroundStyle(GymPalette.muted)
                                Spacer()
                                Image(systemName: "trophy.fill")
                                    .foregroundStyle(GymPalette.accent)
                            }
                            VStack(spacing: 7) {
                                Image(systemName: "crown.fill")
                                    .font(.system(size: 38))
                                    .foregroundStyle(GymPalette.accent)
                                Text("\(round.winner) wins \(round.month)!")
                                    .font(.title2.bold())
                                    .foregroundStyle(GymPalette.ink)
                                Text("\(round.verifiedVisits)/\(round.targetVisits) photo check-ins")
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
                                    .foregroundStyle(GymPalette.ink)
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
                            Text("THE RIVALRY")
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
                            Text("Willy 12 · Dani 11 visits as round winners · 1 title each")
                                .font(.caption)
                                .foregroundStyle(GymPalette.accent)
                        }
                        .font(.subheadline)
                        .foregroundStyle(GymPalette.ink)
                    }

                    GymCard {
                        VStack(alignment: .leading, spacing: 13) {
                            Text("FINAL STRETCH")
                                .font(.caption.bold())
                                .tracking(1.3)
                                .foregroundStyle(GymPalette.accent)
                            Text("3 days to the finish line")
                                .font(.headline)
                                .foregroundStyle(GymPalette.ink)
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
                                .foregroundStyle(GymPalette.accent)
                            Text("Same crew, new promise.")
                                .font(.title3.bold())
                                .foregroundStyle(GymPalette.ink)
                            Text("Pick a different social reward or forfeit for the rematch. Everyone would review the new rules before joining.")
                                .font(.subheadline)
                                .foregroundStyle(GymPalette.muted)
                            TextField("e.g. Winner picks the next group outing", text: $nextStake)
                                .submitLabel(.done)
                                .focused($stakeFocused)
                                .onSubmit { stakeFocused = false }
                                .padding(15)
                                .foregroundStyle(GymPalette.ink)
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
