import SwiftUI
import PhotosUI

/// "Challenge": the main page, about one challenge picked at the top. Each friend is a token on
/// a lane moving towards 100% of the target. The last place is also named under the lanes, so
/// it reads without relying on colour alone.
enum RoundMode: String, CaseIterable, Identifiable {
    case race = "Race"
    case chat = "Chat"
    var id: String { rawValue }
}

struct RoundView: View {
    let name: String
    @Binding var selectedID: String
    @Binding var mode: RoundMode
    /// Room the floating menu takes at the bottom.
    let barHeight: CGFloat
    @State private var showingVerdict = false
    @State private var showingInvite = false
    @State private var showingRules = false
    /// The person whose card is open, from the standings.
    @State private var viewing: DemoMember?
    @State private var adding: AddChallenge?
    @State private var creating = false
    @State private var problem: String?
    /// Reading older messages: a new one must not pull the person down.
    @State private var nearChatEnd = true
    @EnvironmentObject private var account: Account

    /// Another challenge, from inside the app: a new one, or one a friend made.
    private enum AddChallenge: String, Identifiable {
        case create, join
        var id: String { rawValue }
    }

    private var mine: [DemoChallenge] { DemoChallenge.all + DemoChallenge.upcoming + DemoChallenge.finished }

    private var current: DemoChallenge? {
        mine.first { $0.id == selectedID } ?? GymRules.mostUrgent(DemoChallenge.all) ?? mine.first
    }

    private var challenge: DemoChallenge { current ?? .madrid }

    private var showsStartingLine: Bool {
        challenge.result == nil && challenge.isUpcoming
    }

    private var subtitle: String {
        challenge.isUpcoming || challenge.result != nil
            ? "\(GymRules.perWeek(challenge.weeklyTarget)) · \(challenge.durationWeeks) weeks"
            : "Week \(challenge.currentWeek) of \(challenge.durationWeeks) · \(GymRules.perWeek(challenge.weeklyTarget))"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GymBackground()
                if current == nil {
                    empty
                } else {
                    page
                }
            }
            .navigationDestination(isPresented: $showingRules) {
                ChallengeDetailView(challenge: challenge)
            }
            .navigationDestination(isPresented: Binding(get: { mode == .chat && current != nil },
                                                        set: { if !$0 { mode = .race } })) {
                ChatScreen(challenge: challenge)
            }
            .toolbar(.hidden, for: .navigationBar)
        }
        .onAppear {
            // Pinned once, so a check-in doesn't swap the challenge under the person.
            if !mine.contains(where: { $0.id == selectedID }) { selectedID = current?.id ?? "" }
        }
        .onChange(of: mine.map(\.id)) { old, new in
            // A challenge just created, joined or rematched opens straight away.
            if let added = new.first(where: { !old.contains($0) }) {
                selectedID = added
                mode = .race
            }
        }
        .sensoryFeedback(.selection, trigger: selectedID)
        .sensoryFeedback(.selection, trigger: mode)
        .fullScreenCover(isPresented: $showingVerdict) {
            VerdictView(round: .october)
        }
        .sheet(item: $viewing) { member in
            MemberCard(member: member,
                       place: GymRules.place(of: member, in: challenge.members),
                       challenge: challenge)
        }
        .sheet(isPresented: $showingInvite) {
            InviteSheet(challenge: challenge, me: name)
        }
        .sheet(item: $adding) { path in
            switch path {
            case .join:
                JoinChallengeView(account: account) { adding = nil }
            case .create:
                ChallengeSetupPreview(creating: creating) { draft in
                    guard !creating else { return }
                    creating = true
                    Task {
                        defer { creating = false }
                        do {
                            try await account.create(draft)
                            adding = nil
                            // Once this sheet is gone, so the invite can open.
                            try? await Task.sleep(for: .milliseconds(600))
                            if let created = account.created {
                                selectedID = created.id
                                showingInvite = true
                            }
                        } catch {
                            problem = BackendMessage.text(for: error)
                        }
                    }
                }
                .alert("That didn't work", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text(problem ?? "")
                }
            }
        }
    }

    private var page: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                selector
                // The starting line has its own invite button.
                if challenge.canInvite && !showsStartingLine {
                    headerButton("person.badge.plus", label: "Invite friends to \(challenge.name)") { showingInvite = true }
                }
                // While the race is on, chat is the big button under the countdown.
                if challenge.result != nil || showsStartingLine {
                    headerButton("bubble.left.and.bubble.right", label: "Chat") { mode = .chat }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)
            .padding(.bottom, 12)

            ScrollView {
                VStack(alignment: .leading, spacing: 36) {
                    if let result = challenge.result {
                        ResultView(challenge: challenge, result: result)
                            .id(challenge.id)
                    } else if showsStartingLine {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(GymPalette.muted)
                        StartingLine(challenge: challenge) {
                            showingInvite = true
                        }
                    } else {
                        GymCard {
                            VStack(spacing: 16) {
                                CountdownSide(challenge: challenge)
                                chatButton
                            }
                        }
                        raceTrack
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)
                .padding(.bottom, 24 + barHeight)
            }
            .refreshable { await account.refresh() }
        }
    }

    private var chatButton: some View {
        Button { mode = .chat } label: {
            HStack(spacing: 8) {
                Image(systemName: "bubble.left.and.bubble.right.fill")
                Text("Open chat")
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(GymPalette.background)
            .frame(maxWidth: .infinity, minHeight: 44)
            .gymGlass(in: RoundedRectangle(cornerRadius: 12), tint: GymPalette.ink)
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .accessibilityLabel("Chat")
    }

    /// The race as lanes: each person runs towards the finish line, a perfect round
    /// (or the leader, without a weekly goal).
    private var raceTrack: some View {
        let members = ranked
        let leaders = GymRules.leading(members)
        let danger = GymRules.inDanger(members)
        let nobodyYet = members.allSatisfy { $0.verifiedTotal == 0 }
        let finish = challenge.hasGoal
            ? challenge.weeklyTarget * challenge.durationWeeks
            : max(1, members.map(\.verifiedTotal).max() ?? 1)
        return VStack(alignment: .leading, spacing: 14) {
            Text(nobodyYet ? "The first photo takes the lead" : leaders.isEmpty ? "All level" : "Leading the race")
                .font(BrandType.display(36))
                .foregroundStyle(GymPalette.ink)
                .accessibilityAddTraits(.isHeader)
            GymCard {
                VStack(spacing: 18) {
                    ForEach(members) { member in
                        Button { viewing = member } label: {
                            TrackLane(member: member, place: GymRules.place(of: member, in: members), finish: finish,
                                     target: challenge.hasGoal ? challenge.weeklyTarget : nil,
                                     leads: leaders.contains { $0.id == member.id },
                                     last: danger.contains { $0.id == member.id })
                        }
                        .buttonStyle(.plain)
                    }
                    HStack {
                        Spacer()
                        Label(challenge.hasGoal ? "\(finish) visits = perfect round" : "The leader sets the line",
                              systemImage: "flag.checkered")
                            .font(.caption)
                            .foregroundStyle(GymPalette.muted)
                    }
                }
            }
        }
    }

    private func headerButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(GymPalette.ink)
                .frame(width: 44, height: 44)
                .gymGlass(in: Circle())
        }
        .accessibilityLabel(label)
    }

    /// The name sits under the menu, not in its label: iOS animates the label as the menu closes,
    /// and switching quickly left the new name cut to the old one's width.
    private var selector: some View {
        HStack(spacing: 7) {
            Text(challenge.name)
                .font(BrandType.display(42))
                .foregroundStyle(GymPalette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Image(systemName: "chevron.down")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(GymPalette.muted)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .accessibilityHidden(true)
        .overlay { challengeMenu }
    }

    private var challengeMenu: some View {
        Menu {
            Picker("Challenge", selection: Binding(get: { challenge.id }, set: { selectedID = $0 })) {
                ForEach(mine) { item in
                    // A rematch has the same name as the round that ended.
                    Text(item.result != nil ? "\(item.name) · Over" : item.isUpcoming ? "\(item.name) · \(item.startLabel)" : item.name)
                        .tag(item.id)
                }
            }
            Divider()
            if challenge.result == nil && !challenge.isUpcoming {
                Button("Rules & history", systemImage: "list.bullet") { showingRules = true }
            }
            if account.isLive {
                Button("New challenge", systemImage: "plus") { adding = .create }
                Button("Join with a code", systemImage: "envelope.open") { adding = .join }
            }
        } label: {
            Color.clear.contentShape(Rectangle())
        }
        .accessibilityIdentifier("challenge-select")
        .accessibilityLabel("Challenge: \(challenge.name)")
    }

    private var empty: some View {
        VStack(spacing: 12) {
            Spacer()
            Text("No challenges yet")
                .font(BrandType.title(20))
                .foregroundStyle(GymPalette.ink)
                .padding(.bottom, 8)
            if account.isLive {
                PrimaryAction(title: "New challenge", symbol: "plus") { adding = .create }
                GlassAction(title: "Join with a code", symbol: "envelope.open") { adding = .join }
            }
            Spacer()
        }
        .padding(.horizontal, 20)
    }

    private var ranked: [DemoMember] {
        GymRules.ranked(challenge.members, target: challenge.weeklyTarget, weeks: challenge.currentWeek)
    }

}

/// Shared countdown numbers.
private struct Countdown {
    let left: Int
    let progress: Double
    var days: Int { left / 86_400 }
    var clock: String { String(format: "%02d:%02d:%02d", left / 3600 % 24, left / 60 % 60, left % 60) }

    init(_ challenge: DemoChallenge, at date: Date) {
        left = max(0, Int(challenge.countdownEnd.timeIntervalSince(date)))
        let total = Double(challenge.durationWeeks * 7 * 86_400)
        progress = min(1, max(0.02, 1 - Double(left) / total))
    }
}

private struct Ring: View {
    let progress: Double
    let width: CGFloat
    var body: some View {
        ZStack {
            Circle().stroke(GymPalette.raised, lineWidth: width)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(GymPalette.ink, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
    }
}

/// How long is left to win the stake: a small ring with the days, and the stake beside it.
private struct CountdownSide: View {
    let challenge: DemoChallenge
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let c = Countdown(challenge, at: context.date)
            HStack(spacing: 18) {
                ZStack {
                    Ring(progress: c.progress, width: 9)
                    VStack(spacing: -2) {
                        Text("\(c.days)")
                            .font(BrandType.display(46))
                            .foregroundStyle(GymPalette.ink)
                            .contentTransition(.numericText())
                        Text(c.days == 1 ? "day" : "days")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(GymPalette.muted)
                    }
                }
                .frame(width: 112, height: 112)
                VStack(alignment: .leading, spacing: 6) {
                    Text(challenge.stake)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(GymPalette.ink)
                        .lineLimit(4)
                        .minimumScaleFactor(0.75)
                    Text("Week \(challenge.currentWeek) of \(challenge.durationWeeks) · \(GymRules.perWeek(challenge.weeklyTarget))")
                        .font(.subheadline)
                        .foregroundStyle(GymPalette.muted)
                    Text(c.clock)
                        .font(.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(GymPalette.muted)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(GymPalette.raised, in: Capsule())
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(c.days) \(c.days == 1 ? "day" : "days") left. \(challenge.stake)")
        }
    }
}

/// One lane of the race. The bar is how far they've got to the finish line.
private struct TrackLane: View {
    let member: DemoMember
    let place: Int
    let finish: Int
    let target: Int?
    let leads: Bool
    let last: Bool

    private var color: Color {
        leads ? GymPalette.gold : last ? GymPalette.accent : GymPalette.color(for: member.name, isMe: member.isMe)
    }

    var body: some View {
        let share = min(1, Double(member.verifiedTotal) / Double(max(1, finish)))
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("\(place)")
                    .font(.system(size: 15, weight: .bold).monospacedDigit())
                    .foregroundStyle(leads ? GymPalette.gold : GymPalette.muted)
                Text((member.isMe ? "You" : member.name).uppercased())
                    .font(BrandType.display(20))
                    .foregroundStyle(GymPalette.ink)
                if leads { Text("👑") }
                if member.wentToday {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.footnote)
                        .foregroundStyle(GymPalette.good)
                }
                Spacer()
                Text(member.verifiedTotal == 1 ? "1 visit" : "\(member.verifiedTotal) visits")
                    .font(.footnote.weight(.semibold).monospacedDigit())
                    .foregroundStyle(last ? GymPalette.accent : GymPalette.muted)
            }
            GeometryReader { geo in
                let avatar: CGFloat = 30
                let x = max(0, (geo.size.width - avatar) * share)
                ZStack(alignment: .leading) {
                    Capsule().fill(GymPalette.raised).frame(height: 10)
                    Capsule().fill(color).frame(width: x + avatar / 2, height: 10)
                    Group {
                        if member.isMe {
                            MyAvatar(name: member.name, size: avatar)
                        } else {
                            PersonAvatar(name: member.name, size: avatar, photoPath: member.avatarPath)
                        }
                    }
                    .overlay(Circle().strokeBorder(color, lineWidth: 2))
                    .offset(x: x)
                }
                .frame(height: avatar)
            }
            .frame(height: 30)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(place). \(member.isMe ? "You" : member.name), \(member.verifiedTotal) visits, \(weekText)\(member.wentToday ? ", went today" : "")\(last ? ", last" : "")")
    }

    private var weekText: String {
        target.map { "\(min(member.weekCount, $0)) of \($0) this week" } ?? "\(member.weekCount) this week"
    }
}

/// What someone asked to report or block, waiting for a reason or a yes.
struct SafetyRequest: Identifiable {
    enum Action {
        case report(ReportKind, target: String)
        case block, unblock
    }
    let id = UUID()
    let action: Action
    /// The member it's about; empty for a message from someone who left.
    let personID: String
    let name: String

    var asks: Bool { if case .unblock = action { false } else { true } }

    var title: String {
        switch action {
        case .report(.message, _): "Report this message?"
        case .report(.photo, _): "Report this photo?"
        case .report(.person, _): "Report \(name)?"
        case .block: "Block \(name)?"
        case .unblock: "Unblock \(name)?"
        }
    }
}

extension View {
    /// The questions and answers for reporting and blocking, shared by the chat and a person's card.
    func safetyPrompts(_ request: Binding<SafetyRequest?>) -> some View {
        modifier(SafetyPrompts(request: request))
    }
}

private struct SafetyPrompts: ViewModifier {
    @Binding var request: SafetyRequest?
    @EnvironmentObject private var account: Account
    @State private var reported = false
    @State private var problem: String?
    @State private var showingNotice = false

    func body(content: Content) -> some View {
        content
            .confirmationDialog(request?.title ?? "",
                                isPresented: Binding(get: { request?.asks == true }, set: { if !$0 { request = nil } }),
                                titleVisibility: .visible, presenting: request) { request in
                switch request.action {
                case .report:
                    ForEach(ReportReason.allCases) { reason in
                        Button(reason.label) { run(request, reason: reason) }
                    }
                case .block:
                    Button("Block", role: .destructive) { run(request, reason: nil) }
                case .unblock:
                    EmptyView()
                }
                Button("Cancel", role: .cancel) {}
            } message: { request in
                if case .block = request.action {
                    Text("You won't see their messages or photos, or get their notifications. Their visits still count.")
                }
            }
            .onChange(of: request?.id) {
                if let request, case .unblock = request.action {
                    self.request = nil
                    run(request, reason: nil)
                }
            }
            .alert("Thanks for reporting", isPresented: $reported) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("We'll review it within 24 hours.")
            }
            .alert("That didn't work", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(problem ?? "")
            }
            .alert("Reporting and blocking aren't available yet", isPresented: $showingNotice) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Nothing was sent.")
            }
    }

    private func run(_ request: SafetyRequest, reason: ReportReason?) {
        guard account.isLive else {
            showingNotice = true
            return
        }
        Task {
            do {
                switch request.action {
                case let .report(kind, target):
                    try await account.report(kind, target: target, reason: reason ?? .other)
                    reported = true
                case .block: try await account.block(request.personID)
                case .unblock: try await account.unblock(request.personID)
                }
            } catch {
                problem = BackendMessage.text(for: error)
            }
        }
    }
}

/// Closes a card, beside its title rather than in a bar above it.
private struct DoneButton: View {
    let action: () -> Void
    var body: some View {
        Button("Done", action: action)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(GymPalette.ink)
            .padding(.horizontal, 16)
            .frame(height: 40)
            .gymGlass(in: Capsule())
            .contentShape(Capsule())
            .buttonStyle(.plain)
    }
}

/// One person's week in the challenge: a tick on each day they went, today marked, and what is left.
private struct MemberWeek: View {
    let member: DemoMember
    let challenge: DemoChallenge

    private var status: String {
        let done = member.weekCount
        guard challenge.hasGoal else { return done == 1 ? "1 visit" : "\(done) visits" }
        let missing = GymRules.remaining(weekCount: done, target: challenge.weeklyTarget)
        return missing == 0 ? "Week done" : "\(missing) more to go"
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                SectionHeader(title: "This week")
                Spacer()
                Text(status)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(status == "Week done" ? GymPalette.good : GymPalette.muted)
            }
            HStack(spacing: 0) {
                ForEach(DemoDay.week(of: member, in: challenge)) { day in
                    VStack(spacing: 6) {
                        Text(day.label)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(day.mark == .today ? GymPalette.ink : GymPalette.muted)
                        mark(day.mark)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(16)
        .gymGlass(in: RoundedRectangle(cornerRadius: 14))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("This week: \(status)")
    }

    @ViewBuilder private func mark(_ mark: DemoDay.Mark) -> some View {
        switch mark {
        case .visited:
            Image(systemName: "checkmark")
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(GymPalette.good, in: Circle())
        case .today:
            Circle()
                .strokeBorder(GymPalette.ink, lineWidth: 2)
                .frame(width: 30, height: 30)
        case .rest:
            Circle().fill(GymPalette.raised).frame(width: 30, height: 30)
        case .upcoming:
            Circle().strokeBorder(GymPalette.soft, lineWidth: 1.5).frame(width: 30, height: 30)
        }
    }
}

/// One person's round, from the standings: this week, totals, every week so far and their latest photos.
private struct MemberCard: View {
    let member: DemoMember
    let place: Int
    let challenge: DemoChallenge
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var account: Account
    @State private var sending: NudgeLine?
    @State private var sent: NudgeLine?
    @State private var picking = false
    /// The five lines on offer; "Other lines" deals five more.
    @State private var options: [NudgeLine] = []
    /// The card opens just as tall as what it shows.
    @State private var cardHeight: CGFloat = 460
    @State private var problem: String?
    @State private var showingNotice = false
    @State private var safety: SafetyRequest?

    /// Someone else who is still here: they can be reported or blocked.
    private var isFriend: Bool { !member.isMe && !member.id.hasPrefix("former-") }
    private var isBlocked: Bool { account.blocked.contains(member.id) }

    /// Friends can be nudged while the race is on; never yourself, someone who left or someone blocked.
    private var canNudge: Bool {
        isFriend && !isBlocked && challenge.result == nil && !challenge.isUpcoming
    }

    private var stats: GymRules.MemberStats {
        GymRules.memberStats(member, target: challenge.weeklyTarget, currentWeek: challenge.currentWeek)
    }

    var body: some View {
        card
        .alert("That didn't work", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
        .alert("Nudges aren't available yet", isPresented: $showingNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was sent.")
        }
        .safetyPrompts($safety)
        .presentationDetents([.height(cardHeight)])
        .presentationBackground(GymPalette.sheet)
    }

    private var card: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                if challenge.currentWeek > 0, challenge.result == nil {
                    MemberWeek(member: member, challenge: challenge)
                }
                if canNudge { nudge }
                // While choosing a line the card stays about the same height.
                if !stats.weeks.isEmpty, !picking { weeks }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 20)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
        }
    }

    private func open() {
        withAnimation(.snappy) {
            options = Self.deal(after: [])
            picking = true
        }
    }

    /// Five lines at random, none of the ones just shown when there are enough left.
    static func deal(after shown: [NudgeLine]) -> [NudgeLine] {
        let fresh = NudgeLine.allCases.filter { !shown.contains($0) }.shuffled()
        let rest = NudgeLine.allCases.filter { shown.contains($0) }.shuffled()
        return Array((fresh + rest).prefix(5))
    }

    private func close() {
        withAnimation(.snappy) { picking = false }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Group {
                if member.isMe {
                    MyAvatar(name: member.name, size: 48)
                } else {
                    PersonAvatar(name: member.name, size: 48, photoPath: member.avatarPath)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text((member.isMe ? "You" : member.name).uppercased())
                    .font(BrandType.display(28))
                    .foregroundStyle(GymPalette.ink)
                    .lineLimit(1)
                Text("Place \(place) · \(stats.total == 1 ? "1 visit" : "\(stats.total) visits")\(member.wentToday ? " · went today" : "")\(isBlocked ? " · blocked" : "")")
                    .font(.subheadline)
                    .foregroundStyle(member.wentToday ? GymPalette.good : GymPalette.muted)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            if isFriend { moreMenu }
            DoneButton { dismiss() }
        }
    }

    private var moreMenu: some View {
        Menu {
            Button("Report \(member.name)", systemImage: "flag") {
                safety = SafetyRequest(action: .report(.person, target: member.id), personID: member.id, name: member.name)
            }
            if isBlocked {
                Button("Unblock \(member.name)", systemImage: "hand.raised.slash") {
                    safety = SafetyRequest(action: .unblock, personID: member.id, name: member.name)
                }
            } else {
                Button("Block \(member.name)", systemImage: "hand.raised", role: .destructive) {
                    safety = SafetyRequest(action: .block, personID: member.id, name: member.name)
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(GymPalette.ink)
                .frame(width: 40, height: 40)
                .gymGlass(in: Circle())
                .contentShape(Circle())
        }
        .accessibilityLabel("More for \(member.name)")
    }

    /// Pick a line: it reaches only them, as a notification. Once a day per friend.
    private var nudge: some View {
        Group {
            if let sent {
                Label("\(member.name), \(sent.text)", systemImage: "checkmark.circle.fill")
                    .font(.subheadline)
                    .foregroundStyle(GymPalette.good)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .gymGlass(in: RoundedRectangle(cornerRadius: 14))
                    .accessibilityLabel("Nudged \(member.name).")
            } else if picking {
                lines
            } else {
                // One button; five lines open in its place, so the card stays short.
                Button { open() } label: {
                    HStack(spacing: 10) {
                        Text("👀")
                        Text("Nudge \(member.name)")
                            .font(.headline)
                            .foregroundStyle(GymPalette.ink)
                        Spacer(minLength: 8)
                        if sending != nil {
                            ProgressView()
                        } else {
                            Image(systemName: "chevron.down")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(GymPalette.muted)
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(minHeight: 52)
                    .gymGlass(in: RoundedRectangle(cornerRadius: 14))
                    // The whole button takes the tap, not only its text.
                    .contentShape(RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(.plain)
                .disabled(sending != nil)
                .accessibilityLabel("Nudge \(member.name)")
            }
        }
    }

    private var lines: some View {
        VStack(spacing: 8) {
            HStack {
                Text("👀 Nudge \(member.name)")
                    .font(.headline)
                    .foregroundStyle(GymPalette.ink)
                Spacer()
                Button("Close", systemImage: "xmark") { close() }
                    .labelStyle(.iconOnly)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(GymPalette.muted)
                    .frame(width: 32, height: 32)
                    .contentShape(Circle())
                    .buttonStyle(.plain)
            }
            ForEach(options) { line in
                Button {
                    close()
                    send(line)
                } label: {
                    HStack(spacing: 10) {
                        Text(line.label)
                            .font(.subheadline)
                            .foregroundStyle(GymPalette.ink)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 8)
                        Image(systemName: "paperplane")
                            .font(.footnote)
                            .foregroundStyle(GymPalette.muted)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .gymGlass(in: RoundedRectangle(cornerRadius: 12))
                    .contentShape(RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(line.label)
                .accessibilityIdentifier("nudge-line")
            }
            Button {
                withAnimation(.snappy) { options = Self.deal(after: options) }
            } label: {
                Label("Other lines", systemImage: "dice")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GymPalette.muted)
                    .frame(maxWidth: .infinity, minHeight: 40)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Other lines")
        }
    }

    private func send(_ line: NudgeLine) {
        guard account.isLive else {
            showingNotice = true
            return
        }
        sending = line
        Task {
            do {
                try await account.nudge(member, in: challenge, line: line)
                withAnimation(.snappy) { sent = line }
            } catch {
                problem = BackendMessage.text(for: error)
            }
            sending = nil
        }
    }

    private var weeks: some View {
        let top = max(stats.bestWeek, challenge.hasGoal ? challenge.weeklyTarget : 1, 1)
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Week by week")
            HStack(alignment: .bottom, spacing: 8) {
                ForEach(Array(stats.weeks.enumerated()), id: \.offset) { index, count in
                    let current = index == stats.weeks.count - 1
                    let reached = challenge.hasGoal && count >= challenge.weeklyTarget
                    VStack(spacing: 4) {
                        Text("\(count)")
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(GymPalette.ink)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(reached ? GymPalette.good : current ? GymPalette.ink : GymPalette.soft)
                            .frame(height: max(4, 40 * CGFloat(count) / CGFloat(top)))
                        Text("W\(index + 1)")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(current ? GymPalette.ink : GymPalette.muted)
                    }
                    .frame(maxWidth: 36)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Week \(index + 1): \(count) \(count == 1 ? "visit" : "visits")")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .gymGlass(in: RoundedRectangle(cornerRadius: 14))
    }
}

/// A challenge's chat on its own screen, with a way back.
private struct ChatScreen: View {
    let challenge: DemoChallenge
    @Environment(\.dismiss) private var dismiss
    /// Reading older messages: a new one must not pull the person down.
    @State private var nearEnd = true

    var body: some View {
        ZStack {
            GymBackground()
            VStack(spacing: 0) {
                ZStack {
                    Text(challenge.name)
                        .font(BrandType.title(18))
                        .foregroundStyle(GymPalette.ink)
                        .lineLimit(1)
                        .padding(.horizontal, 56)
                    HStack {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(GymPalette.ink)
                                .frame(width: 44, height: 44)
                                .gymGlass(in: Circle())
                        }
                        .accessibilityLabel("Back")
                        Spacer()
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 8)

                ScrollViewReader { proxy in
                    ScrollView {
                        ChallengeChat(challenge: challenge, nearEnd: nearEnd) {
                            withAnimation { proxy.scrollTo(ChallengeChat.endID, anchor: .bottom) }
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 4)
                        .padding(.bottom, 16)
                    }
                    .defaultScrollAnchor(.bottom)
                    .scrollDismissesKeyboard(.interactively)
                    .onScrollGeometryChange(for: Bool.self) { $0.visibleRect.maxY > $0.contentSize.height - 160 } action: { _, near in
                        nearEnd = near
                    }
                    .safeAreaInset(edge: .bottom) {
                        ChatComposer(challenge: challenge) {
                            withAnimation { proxy.scrollTo(ChallengeChat.endID, anchor: .bottom) }
                        }
                    }
                }
            }
        }
        .hidesBarKeepingSwipeBack()
    }
}

/// A challenge's chat: check-in photos as posts, friends' messages and short game notes.
/// With example data, posting and reacting say they are not available.
struct ChallengeChat: View {
    static let endID = "chat-end"

    let challenge: DemoChallenge
    let nearEnd: Bool
    let scrollToEnd: () -> Void
    @EnvironmentObject private var account: Account
    @State private var problem: String?
    @State private var showingNotice = false
    /// The check-in whose reaction choices are open, if any.
    @State private var picking: String?
    @State private var safety: SafetyRequest?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(challenge.chat) { item in
                switch item.kind {
                case let .checkIn(person, visit, caption, reactions):
                    reportable(checkInPost(id: item.id, person: person, visit: visit, caption: caption, reactions: reactions, time: item.time,
                                           photo: item.photo, avatarPath: item.avatarPath),
                               kind: .photo, item: item, person: person, mine: item.memberID == DemoChallenge.meID)
                // Nudges were posted in the chat until 21 December 2026; old ones still look like this.
                case let .message(person, text) where text.hasPrefix("👀 ") && text.contains(", "):
                    nudgeNote(person: person, text: text, time: item.time, isMine: item.isMine)
                case let .message(person, text):
                    reportable(message(person: person, text: text, time: item.time, isMine: item.isMine, avatarPath: item.avatarPath),
                               kind: .message, item: item, person: person, mine: item.isMine)
                case let .system(text, symbol, alert):
                    systemNote(text: text, symbol: symbol, alert: alert)
                }
            }
            Color.clear.frame(height: 1).id(Self.endID)
        }
        .onAppear {
            PushDelegate.openChat = challenge.id
            if account.isLive { scrollToEnd() }
        }
        .onDisappear { PushDelegate.openChat = nil }
        .onChange(of: challenge.chat.last?.id) {
            if account.isLive, nearEnd || challenge.chat.last?.isMine == true { scrollToEnd() }
        }
        .task {
            // New messages while the chat is open.
            while account.isLive {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                await account.refresh()
            }
        }
        .alert("That didn't work", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
        .alert("Chat isn't available yet", isPresented: $showingNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was posted or sent.")
        }
        .safetyPrompts($safety)
    }

    /// Someone else's message or photo: hold it to report it or block whoever sent it.
    @ViewBuilder
    private func reportable(_ view: some View, kind: ReportKind, item: DemoChatItem, person: String, mine: Bool) -> some View {
        if mine {
            view
        } else {
            view.contextMenu {
                Button("Report", systemImage: "flag") {
                    safety = SafetyRequest(action: .report(kind, target: item.id), personID: item.memberID ?? "", name: person)
                }
                if let memberID = item.memberID, !memberID.hasPrefix("former-") {
                    Button("Block \(person)", systemImage: "hand.raised", role: .destructive) {
                        safety = SafetyRequest(action: .block, personID: memberID, name: person)
                    }
                }
            }
        }
    }

    private func checkInPost(id: String, person: String, visit: String, caption: String,
                             reactions: [DemoReaction], time: String,
                             photo: PhotoRef?, avatarPath: String?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                PersonAvatar(name: person, size: 36, photoPath: avatarPath)
                Text("\(person) checked in · \(visit)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GymPalette.ink)
            }
            // Sample posts have no real photo: a dim stand-in with the same stamp a check-in gets.
            RoundedRectangle(cornerRadius: 12)
                .fill(LinearGradient(colors: [Color(white: 0.36), Color(white: 0.16), Color(white: 0.09)],
                                     startPoint: .top, endPoint: .bottom))
                .aspectRatio(4 / 5, contentMode: .fit)
                .overlay {
                    Image(systemName: "dumbbell.fill")
                        .font(.system(size: 54))
                        .foregroundStyle(.white.opacity(0.18))
                }
                .overlay {
                    if let photo { RemotePhoto(ref: photo) { Color.clear } }
                }
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .overlay(alignment: .bottomLeading) {
                    PhotoStamp(text: time).padding(10)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Check-in photo from \(person), \(time)")
            if !caption.isEmpty {
                Text(caption)
                    .font(.subheadline)
                    .foregroundStyle(GymPalette.ink)
            }
            HStack(spacing: 8) {
                // While the choices are open they take the whole row, so five counts never squeeze it.
                ForEach(picking == id ? [] : reactions) { reaction in
                    Button {
                        react(reaction.emoji, to: id, on: !reaction.mine)
                    } label: {
                        Text("\(reaction.emoji) \(reaction.count)")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(GymPalette.ink)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .gymGlass(in: Capsule())
                            .overlay(Capsule().strokeBorder(reaction.mine ? GymPalette.accent : .clear, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(reaction.emoji) \(reaction.count)")
                    .accessibilityAddTraits(reaction.mine ? .isSelected : [])
                }
                if picking == id {
                    // The choices open in a row where the button was; picking one or tapping × closes it.
                    HStack(spacing: 2) {
                        ForEach(DemoReaction.choices, id: \.self) { emoji in
                            Button {
                                withAnimation(.snappy(duration: 0.2)) { picking = nil }
                                react(emoji, to: id, on: true)
                            } label: {
                                Text(emoji)
                                    .font(.title3)
                                    .frame(width: 38, height: 36)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(emoji)
                        }
                        Button {
                            withAnimation(.snappy(duration: 0.2)) { picking = nil }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(GymPalette.muted)
                                .frame(width: 30, height: 36)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Close reactions")
                    }
                    .padding(.horizontal, 4)
                    .gymGlass(in: Capsule())
                    .transition(.scale(scale: 0.6, anchor: .leading).combined(with: .opacity))
                } else {
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { picking = id }
                    } label: {
                        Image(systemName: "face.smiling")
                            .foregroundStyle(GymPalette.muted)
                            .frame(width: 36, height: 36)
                            .background(GymPalette.raised, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add a reaction")
                }
            }
        }
        .padding(14)
        .shadSurface()
    }

    private func message(person: String, text: String, time: String, isMine: Bool, avatarPath: String?) -> some View {
        HStack(alignment: .bottom, spacing: 8) {
            if isMine { Spacer(minLength: 40) } else { PersonAvatar(name: person, size: 30, photoPath: avatarPath) }
            VStack(alignment: isMine ? .trailing : .leading, spacing: 3) {
                if !isMine {
                    Text(person)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(GymPalette.muted)
                }
                Text(text)
                    .font(.subheadline)
                    .foregroundStyle(isMine ? GymPalette.background : GymPalette.ink)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(isMine ? GymPalette.ink : GymPalette.raised, in: RoundedRectangle(cornerRadius: 12))
                Text(time)
                    .font(.caption2)
                    .foregroundStyle(GymPalette.muted)
            }
            if !isMine { Spacer(minLength: 40) }
        }
        .accessibilityElement(children: .combine)
    }

    /// A nudge posted by the server ("👀 Carla, the dinner bill…"), shown as its own card.
    private func nudgeNote(person: String, text: String, time: String, isMine: Bool) -> some View {
        let body = text.dropFirst(2)
        let target = body.prefix { $0 != "," }
        let line = body.dropFirst(target.count + 2)
        return VStack(alignment: .leading, spacing: 6) {
            Label("\(isMine ? "You" : person) nudged \(target)", systemImage: "eyes")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(GymPalette.gold)
            Text(line.prefix(1).uppercased() + line.dropFirst())
                .font(.subheadline)
                .foregroundStyle(GymPalette.ink)
            Text(time)
                .font(.caption2)
                .foregroundStyle(GymPalette.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(GymPalette.gold.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(GymPalette.gold.opacity(0.35), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func systemNote(text: String, symbol: String, alert: Bool) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(alert ? GymPalette.accent : GymPalette.muted)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    private func react(_ emoji: String, to checkIn: String, on: Bool) {
        guard account.isLive else {
            showingNotice = true
            return
        }
        Task {
            do { try await account.react(emoji, to: checkIn, in: challenge, on: on) } catch { problem = BackendMessage.text(for: error) }
        }
    }
}

/// Where messages are written, always at hand under the chat.
private struct ChatComposer: View {
    let challenge: DemoChallenge
    let scrollToEnd: () -> Void
    @EnvironmentObject private var account: Account
    @FocusState private var typing: Bool
    @State private var draft = ""
    /// Belongs to the draft: sending it again after a failure can't post it twice.
    @State private var draftID = UUID()
    @State private var sending = false
    @State private var problem: String?
    @State private var showingNotice = false

    var body: some View {
        HStack(spacing: 8) {
            TextField("Message \(challenge.name)", text: $draft)
                .font(.subheadline)
                .foregroundStyle(GymPalette.ink)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .shadSurface()
                .submitLabel(.send)
                .focused($typing)
                .onChange(of: typing) { _, on in if on { scrollToEnd() } }
                .onSubmit { send() }
                .onChange(of: draft) { _, text in
                    if text.count > 500 { draft = String(text.prefix(500)) }
                }
                .disabled(sending)
            Button(action: send) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(GymPalette.background)
                    .frame(width: 44, height: 44)
                    .background(draft.trimmingCharacters(in: .whitespaces).isEmpty ? GymPalette.soft : GymPalette.ink,
                                in: Circle())
            }
            .disabled(sending || draft.trimmingCharacters(in: .whitespaces).isEmpty)
            .accessibilityLabel("Send message")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .alert("Your message wasn't sent", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
        .alert("Chat isn't available yet", isPresented: $showingNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was posted or sent.")
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !sending else { return }
        guard account.isLive else {
            showingNotice = true
            return
        }
        sending = true
        Task {
            do {
                try await account.send(id: draftID, text, to: challenge)
                draft = ""
                draftID = UUID()
            } catch {
                problem = BackendMessage.text(for: error)
            }
            sending = false
        }
    }
}

private struct RaceLane: View {
    let member: DemoMember
    /// Nil without a weekly goal: the lane has no finish line then.
    let percent: Int?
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
                let progress = CGFloat(min(max(percent ?? 0, 0), 100)) / 100
                let tokenSize: CGFloat = 34
                // The token travels the whole lane, so 92% and 100% don't look the same.
                let travelled = (width - tokenSize) * progress
                ZStack(alignment: .leading) {
                    Capsule().fill(GymPalette.raised).frame(height: 4)
                    Capsule().fill(inDanger ? GymPalette.accent : GymPalette.color(for: member.name, isMe: member.isMe))
                        .frame(width: travelled + tokenSize / 2, height: 4)
                        .opacity(progress > 0 ? 1 : 0)
                    token
                        .frame(width: tokenSize, height: tokenSize)
                        .offset(x: travelled)
                }
                .frame(height: proxy.size.height)
            }
            .frame(height: 40)
            if let percent {
                Text(verbatim: "\(percent)%")
                    .font(BrandType.title(15))
                    .foregroundStyle(inDanger ? GymPalette.accent : GymPalette.ink)
                    .frame(width: 44, alignment: .trailing)
            }
        }
        .frame(height: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(member.isMe ? "You" : member.name)\(percent.map { ", \($0)%" } ?? "")\(inDanger ? ", last" : "")")
    }

    private var token: some View {
        Group {
            if member.isMe {
                MyAvatar(name: member.name, size: 34)
            } else {
                PersonAvatar(name: member.name, size: 34, photoPath: member.avatarPath)
            }
        }
        .overlay(Circle().strokeBorder(inDanger ? GymPalette.accent : GymPalette.surface, lineWidth: 2.5))
    }
}

/// Rules & history of one challenge. The race and this week live in Round; this is the deal
/// everyone accepted, and how past rounds went.
struct ChallengeDetailView: View {
    private enum DetailSection: String, CaseIterable, Identifiable {
        case rules = "Rules", history = "History"
        var id: String { rawValue }
    }

    let challenge: DemoChallenge
    @Environment(\.dismiss) private var dismiss
    @State private var section = DetailSection.rules
    @State private var showingVerdict = false

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.headline)
                            .foregroundStyle(GymPalette.ink)
                            .frame(width: 44, height: 44)
                            .gymGlass(in: Circle())
                    }
                    .accessibilityLabel("Back")

                    VStack(alignment: .leading, spacing: 6) {
                        Text(challenge.name)
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(GymPalette.muted)
                        Text("Rules & history")
                            .font(BrandType.display(36))
                            .tracking(-1)
                            .foregroundStyle(GymPalette.ink)
                    }

                    if challenge.createdByMe && challenge.code != nil {
                        ChallengePhotoPicker(challenge: challenge, size: 72)
                    }

                    Picker("Section", selection: $section) {
                        ForEach(DetailSection.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    switch section {
                    case .rules: rules
                    case .history: history
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 12)
                .padding(.bottom, 30)
            }
        }
        .hidesBarKeepingSwipeBack()
        .sensoryFeedback(.selection, trigger: section)
        .fullScreenCover(isPresented: $showingVerdict) {
            VerdictView(round: .october)
        }
    }

    // MARK: Rules

    private var rules: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Text("THE STAKE")
                    .font(.caption.weight(.bold))
                    .tracking(1.3)
                    .foregroundStyle(GymPalette.accent)
                Text(challenge.stake)
                    .font(BrandType.display(28))
                    .tracking(-0.6)
                    .foregroundStyle(GymPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .shadSurface()

            GymCard {
                VStack(alignment: .leading, spacing: 0) {
                    SectionHeader(title: "The deal")
                        .padding(.bottom, 4)
                    ForEach(Array(deal.enumerated()), id: \.offset) { index, item in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: item.symbol)
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(GymPalette.accent)
                                .frame(width: 24)
                                .padding(.top, 2)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title)
                                    .font(BrandType.title(16))
                                    .foregroundStyle(GymPalette.ink)
                                Text(item.detail)
                                    .font(.footnote)
                                    .foregroundStyle(GymPalette.muted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(alignment: .top) {
                            if index > 0 { Rectangle().fill(GymPalette.line).frame(height: 1) }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
            }

            Label("Same for everyone, and they can't change mid-round.",
                  systemImage: "lock")
                .font(.footnote)
                .foregroundStyle(GymPalette.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var deal: [(symbol: String, title: String, detail: String)] {
        // Real challenges don't have jokers or a completion bar yet, so they aren't promised.
        let notLiveYet: Set = ["shield", "checkmark.seal"]
        return allRules.filter { challenge.code == nil || !notLiveYet.contains($0.symbol) }
    }

    private var allRules: [(symbol: String, title: String, detail: String)] {
        [
            challenge.hasGoal
                ? ("calendar", "\(challenge.weeklyTarget) visits a week",
                   "7 days from the start. Extra visits don't carry over to the next week.")
                : ("calendar", "Most visits wins", "No weekly goal. Every visit counts, one a day."),
            ("clock", "\(challenge.durationWeeks) weeks",
             challenge.isUpcoming ? challenge.startLabel + "."
                 : "Week \(challenge.currentWeek) of \(challenge.durationWeeks) now."),
            ("camera", "One photo per visit",
             "Taken on the spot with the camera, rear or selfie. One visit a day counts."),
            ("shield", "2 jokers each",
             "Miss a week for a trip or a cold without dropping out."),
            ("checkmark.seal", "90% to finish clean",
             "Finish with at least 90% of your visits verified."),
            ("eye", "Friends are the referees",
             "Anyone can react 🤨 to a photo that looks off.")
        ]
    }

    // MARK: History

    @ViewBuilder
    private var history: some View {
        VStack(alignment: .leading, spacing: 20) {
            let weeks = GymRules.teamWeeks(challenge)
            if !weeks.isEmpty {
                GymCard {
                    VStack(alignment: .leading, spacing: 12) {
                        SectionHeader(title: "This round", detail: "The whole crew, week by week")
                        ForEach(weeks) { week in
                            HStack(spacing: 12) {
                                Text("W\(week.id)")
                                    .font(.footnote.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(GymPalette.muted)
                                    .frame(width: 28, alignment: .leading)
                                GeometryReader { proxy in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(GymPalette.raised)
                                        Capsule()
                                            .fill(week.done >= week.target ? GymPalette.good : GymPalette.ink)
                                            .frame(width: proxy.size.width * CGFloat(week.done) / CGFloat(max(week.target, 1)))
                                    }
                                }
                                .frame(height: 10)
                                Text(challenge.hasGoal ? "\(week.done)/\(week.target)" : "\(week.done)")
                                    .font(.footnote.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(GymPalette.ink)
                                    .frame(width: 44, alignment: .trailing)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(challenge.hasGoal ? "Week \(week.id): \(week.done) of \(week.target) visits as a crew"
                                                : "Week \(week.id): \(week.done) visits as a crew")
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Past rounds",
                              detail: challenge.pastRounds.isEmpty ? "" : "\(challenge.pastRounds.count) played")
                if challenge.pastRounds.isEmpty {
                    Text(challenge.isUpcoming
                         ? "Nothing yet. The first round starts soon."
                         : "This is the first round.")
                        .font(.subheadline)
                        .foregroundStyle(GymPalette.muted)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(GymPalette.soft, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
                } else {
                    ForEach(challenge.pastRounds) { round in
                        pastRound(round)
                    }
                }
            }
        }
    }

    private func pastRound(_ round: DemoPastRound) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(round.month)
                    .font(BrandType.display(22))
                    .foregroundStyle(GymPalette.ink)
                Spacer()
                Text(round.stake)
                    .font(.caption)
                    .foregroundStyle(GymPalette.muted)
            }
            HStack(spacing: 18) {
                outcome(name: round.winner, label: "Won", symbol: "crown.fill", tint: GymPalette.gold)
                outcome(name: round.payer, label: round.paid ? "Paid up ✓" : "Still owes", symbol: nil,
                        tint: round.paid ? GymPalette.muted : GymPalette.accent)
            }
            if round.hasVerdict {
                GlassAction(title: "See \(round.month)'s verdict", symbol: "arrow.right") { showingVerdict = true }
            }
        }
        .padding(16)
        .shadSurface()
        .accessibilityElement(children: .contain)
    }

    private func outcome(name: String, label: String, symbol: String?, tint: Color) -> some View {
        HStack(spacing: 10) {
            PersonAvatar(name: name, size: 38)
                .overlay(alignment: .topTrailing) {
                    if let symbol {
                        Image(systemName: symbol)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(tint)
                            .offset(x: 4, y: -6)
                    }
                }
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(BrandType.title(15))
                    .foregroundStyle(GymPalette.ink)
                Text(label)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(tint)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

private enum VerdictNotice: String, Identifiable {
    case proof, share, rematch
    var id: String { rawValue }
}

/// The end of a monthly round: the winner is revealed, the final table shows who pays, the
/// stake is called out, a story card is ready to share, and the rematch is one tap away.
/// Proof, sharing and the rematch need the backend, so they say so instead of pretending.
struct VerdictView: View {
    let round: DemoMonthlyRound
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var stakeFocused: Bool
    @State private var revealed = false
    @State private var nextStake = ""
    @State private var notice: VerdictNotice?
    @State private var proofItem: PhotosPickerItem?
    @State private var proofImage: UIImage?

    private var table: [DemoStanding] { GymRules.finalStandings(round.standings) }
    private var loser: DemoStanding? { table.count > 1 ? table.last : nil }

    var body: some View {
        ZStack {
            GymBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    HStack {
                        Spacer()
                        Button("Close", systemImage: "xmark") { dismiss() }
                            .labelStyle(.iconOnly)
                            .foregroundStyle(GymPalette.ink)
                            .frame(width: 44, height: 44)
                            .gymGlass(in: Circle())
                            .accessibilityLabel("Close verdict")
                    }
                    hero
                    standings
                    stakeCard
                    shareCard
                    rematch
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 20)
            }
            if revealed { Confetti() }
        }
        .sensoryFeedback(.success, trigger: revealed)
        .onAppear {
            if reduceMotion {
                revealed = true
            } else {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.7).delay(0.15)) { revealed = true }
            }
        }
        .alert(item: $notice) { notice in
            switch notice {
            case .proof:
                Alert(title: Text("Proof isn't available yet"),
                      message: Text("Nothing was uploaded."),
                      dismissButton: .cancel(Text("OK")))
            case .share:
                Alert(title: Text("Sharing arrives with real results"),
                      message: Text("Nothing was shared."),
                      dismissButton: .cancel(Text("OK")))
            case .rematch:
                Alert(title: Text("Rematch isn't available yet"),
                      message: Text("Your proposed stake: \(nextStake.trimmingCharacters(in: .whitespacesAndNewlines)). Nobody was invited and no challenge was created."),
                      dismissButton: .cancel(Text("OK")))
            }
        }
    }

    private var hero: some View {
        VStack(spacing: 14) {
            Text("\(round.challengeName.uppercased()) · \(round.month.uppercased()) FINAL")
                .font(.caption.weight(.bold))
                .tracking(1.4)
                .foregroundStyle(GymPalette.muted)
            ZStack(alignment: .top) {
                PersonAvatar(name: round.winner, size: 120)
                    .padding(6)
                    .overlay(Circle().strokeBorder(GymPalette.gold, lineWidth: 3))
                    .padding(.top, 26)
                Image(systemName: "crown.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(GymPalette.gold)
                    .rotationEffect(.degrees(revealed ? -8 : -30))
                    .offset(x: 34)
                    .opacity(revealed ? 1 : 0)
            }
            .scaleEffect(revealed ? 1 : 0.6)
            .opacity(revealed ? 1 : 0)
            .accessibilityHidden(true)
            Text("\(round.winner) wins \(round.month).")
                .font(BrandType.display(40))
                .tracking(-1.2)
                .multilineTextAlignment(.center)
                .foregroundStyle(GymPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text(round.verifiedVisits == round.targetVisits
                 ? "\(round.verifiedVisits) of \(round.targetVisits) visits · a perfect month"
                 : "\(round.verifiedVisits) of \(round.targetVisits) visits")
                .font(.subheadline)
                .foregroundStyle(GymPalette.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private var standings: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Final table", detail: "\(round.targetVisits) visits to hit")
            GymCard {
                VStack(spacing: 0) {
                    ForEach(Array(table.enumerated()), id: \.element.id) { index, row in
                        let pays = row.id == loser?.id
                        let percent = GymRules.completionPercent(verified: row.visits, target: round.targetVisits, weeks: 1)
                        HStack(spacing: 12) {
                            Text("\(index + 1)")
                                .font(BrandType.display(17))
                                .foregroundStyle(index == 0 ? GymPalette.gold : GymPalette.muted)
                                .frame(width: 18)
                            if row.isMe {
                                MyAvatar(name: row.name, size: 36)
                            } else {
                                PersonAvatar(name: row.name, size: 36)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.isMe ? "You" : row.name)
                                    .font(.subheadline.weight(row.isMe ? .bold : .semibold))
                                    .foregroundStyle(GymPalette.ink)
                                Text(index == 0 ? "Winner" : pays ? "Pays up" : "\(row.visits)/\(round.targetVisits) visits")
                                    .font(.caption.weight(pays || index == 0 ? .semibold : .regular))
                                    .foregroundStyle(pays ? GymPalette.accent : index == 0 ? GymPalette.gold : GymPalette.muted)
                            }
                            Spacer()
                            Text(verbatim: "\(percent)%")
                                .font(BrandType.title(17))
                                .foregroundStyle(pays ? GymPalette.accent : GymPalette.ink)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, pays ? 8 : 0)
                        .background {
                            if pays {
                                RoundedRectangle(cornerRadius: 12)
                                    .strokeBorder(GymPalette.accent, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                            }
                        }
                        .opacity(revealed ? 1 : 0)
                        .offset(y: revealed ? 0 : 12)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.35).delay(0.35 + Double(index) * 0.08),
                                   value: revealed)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var stakeCard: some View {
        if let loser {
            VStack(alignment: .leading, spacing: 14) {
                Text("THE STAKE · \(round.stake.uppercased())")
                    .font(.caption.weight(.bold))
                    .tracking(1.3)
                    .foregroundStyle(GymPalette.muted)
                HStack(spacing: 14) {
                    PersonAvatar(name: loser.name, size: 52)
                        .padding(3)
                        .overlay(Circle().strokeBorder(GymPalette.accent, style: StrokeStyle(lineWidth: 2, dash: [4, 3])))
                    Text(round.consequence)
                        .font(BrandType.display(26))
                        .tracking(-0.6)
                        .foregroundStyle(GymPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text("When it's paid, add a photo as proof: the receipt, the dinner, anything. It goes to the chat.")
                    .font(.subheadline)
                    .foregroundStyle(GymPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
                if let proofImage {
                    Image(uiImage: proofImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .accessibilityLabel("Proof photo")
                    GlassAction(title: "Post proof to the chat", symbol: "paperplane.fill") { notice = .proof }
                }
                // Proof can come from the library: a receipt or a photo from last night.
                PhotosPicker(selection: $proofItem, matching: .images) {
                    Label(proofImage == nil ? "Add proof it's paid" : "Choose another photo", systemImage: "photo.on.rectangle")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(GymPalette.ink)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 48)
                        .gymGlass(in: Capsule())
                        .overlay(Capsule().strokeBorder(GymPalette.line))
                }
                .accessibilityLabel(proofImage == nil ? "Add proof it's paid" : "Choose another proof photo")
            }
            .task(id: proofItem) {
                guard let proofItem,
                      let data = try? await proofItem.loadTransferable(type: Data.self),
                      let image = UIImage(data: data) else { return }
                proofImage = image
            }
            .padding(18)
            .shadSurface()
        }
    }

    private var shareCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Share the result", detail: "Story format")
            VerdictStoryCard(round: round, table: table)
                .frame(width: 220, height: 391)
                .frame(maxWidth: .infinity)
            GlassAction(title: "Share to stories", symbol: "square.and.arrow.up") { notice = .share }
        }
    }

    private var rematch: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Same crew, \(round.nextMonth)?")
                .font(BrandType.display(28))
                .tracking(-0.8)
                .foregroundStyle(GymPalette.ink)
            Text("Pick the next stake. Everyone sees the rules before they're in.")
                .font(.subheadline)
                .foregroundStyle(GymPalette.muted)
            FlowChips(items: DemoMonthlyRound.stakeIdeas, selected: nextStake) { idea in
                nextStake = idea
                stakeFocused = false
            }
            TextField("Or write your own", text: $nextStake)
                .submitLabel(.done)
                .focused($stakeFocused)
                .onSubmit { stakeFocused = false }
                .foregroundStyle(GymPalette.ink)
                .padding(15)
                .shadSurface()
                .accessibilityLabel("Next round social stake")
                .onChange(of: nextStake) { _, text in
                    if text.count > 120 { nextStake = String(text.prefix(120)) }
                }
            PrimaryAction(title: "Propose \(round.nextMonth) rematch", symbol: "arrow.triangle.2.circlepath",
                          enabled: !nextStake.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                stakeFocused = false
                notice = .rematch
            }
        }
    }
}

/// Stake idea chips that wrap onto as many lines as needed.
private struct FlowChips: View {
    let items: [String]
    let selected: String
    let pick: (String) -> Void

    var body: some View {
        WrapLayout(spacing: 8) {
            ForEach(items, id: \.self) { item in
                let isOn = item == selected
                Button { pick(item) } label: {
                    Text(item)
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(isOn ? GymPalette.background : GymPalette.ink)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 40)
                        .background(isOn ? GymPalette.ink : Color.clear, in: Capsule())
                        .overlay(Capsule().strokeBorder(isOn ? Color.clear : GymPalette.soft, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}

private struct WrapLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: min(widest, width), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// The 9:16 card people would post to their stories. Always ink and paper with the red dot,
/// whatever the appearance, so it looks the same everywhere it is shared.
private struct VerdictStoryCard: View {
    let round: DemoMonthlyRound
    let table: [DemoStanding]
    private let ink = Color(light: 0x1A1714, dark: 0x1A1714)
    private let paper = Color(light: 0xF4F1EA, dark: 0xF4F1EA)
    private let red = Color(light: 0xA1A1AA, dark: 0xA1A1AA)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(round.challengeName) · \(round.month)")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(paper.opacity(0.7))
            Spacer(minLength: 0)
            Image(systemName: "crown.fill")
                .font(.system(size: 22))
                .foregroundStyle(red)
            Text("\(round.winner)\nwins.")
                .font(.system(size: 34, weight: .heavy))
                .tracking(-1)
                .foregroundStyle(paper)
                .lineSpacing(-4)
            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(table.enumerated()), id: \.element.id) { index, row in
                    HStack {
                        Text("\(index + 1)  \(row.name)")
                        Spacer()
                        Text("\(row.visits)/\(round.targetVisits)")
                    }
                    .font(.system(size: 11, weight: index == 0 ? .bold : .medium))
                    .foregroundStyle(index == table.count - 1 ? red : paper)
                }
            }
            .padding(.top, 4)
            Text(round.consequence)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(red, in: Capsule())
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                Text("allin")
                    .font(.system(size: 15, weight: .heavy))
                    .foregroundStyle(paper)
                Circle().fill(red).frame(width: 6, height: 6)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(ink, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Story card: \(round.winner) wins \(round.month). \(round.consequence).")
    }
}

/// A challenge before its first day: when it starts and who is in, lined up at zero.
private struct StartingLine: View {
    let challenge: DemoChallenge
    let invite: () -> Void
    @EnvironmentObject private var account: Account
    @State private var confirming = false
    @State private var problem: String?

    private var leaveTitle: String { challenge.createdByMe ? "Cancel challenge" : "Leave challenge" }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text(challenge.waitingForFriend ? "Day one is the day a friend joins."
                 : challenge.startsIn == 1 ? "Day one is tomorrow." : "Day one is in \(challenge.startsIn) days.")
                .font(BrandType.title(20))
                .foregroundStyle(GymPalette.accent)

            GymCard {
                VStack(alignment: .leading, spacing: 4) {
                    SectionHeader(title: challenge.stake)
                        .padding(.bottom, 6)
                    ForEach(challenge.members) { member in
                        RaceLane(member: member, percent: challenge.hasGoal ? 0 : nil, inDanger: false)
                    }
                }
            }

            if challenge.canStartNow {
                StartNowButton(challenge: challenge)
            }
            if challenge.canInvite {
                GlassAction(title: "Invite friends", symbol: "person.badge.plus", action: invite)
            }
            if account.isLive {
                Button(leaveTitle, role: .destructive) { confirming = true }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(GymPalette.accent)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .alert(challenge.createdByMe ? "Cancel \(challenge.name) for everyone?" : "Leave \(challenge.name)?",
                           isPresented: $confirming) {
                        Button(challenge.createdByMe ? "Cancel it" : "Leave", role: .destructive) {
                            Task {
                                do { try await account.leave(challenge) } catch { problem = BackendMessage.text(for: error) }
                            }
                        }
                        Button("Keep it", role: .cancel) {}
                    }
                    .alert("That didn't work", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                        Button("OK", role: .cancel) {}
                    } message: {
                        Text(problem ?? "")
                    }
            }
        }
    }
}

/// Starts a real challenge today, for its creator, once a friend is in. Nobody else can join after.
struct StartNowButton: View {
    let challenge: DemoChallenge
    @EnvironmentObject private var account: Account
    @State private var confirming = false
    @State private var busy = false
    @State private var problem: String?

    var body: some View {
        PrimaryAction(title: busy ? "Starting…" : "Start today", symbol: "flag.checkered", enabled: !busy) {
            confirming = true
        }
        .alert("Start \(challenge.name) today?", isPresented: $confirming) {
            Button("Start today") {
                busy = true
                Task {
                    do { try await account.startNow(challenge) } catch { problem = BackendMessage.text(for: error) }
                    busy = false
                }
            }
            Button("Not yet", role: .cancel) {}
        } message: {
            Text("Once it starts, nobody else can join.")
        }
        .alert("That didn't work", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(problem ?? "")
        }
    }
}
