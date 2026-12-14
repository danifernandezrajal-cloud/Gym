import SwiftUI
import PhotosUI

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
    @State private var selectedID = (DemoChallenge.all + DemoChallenge.upcoming).first?.id ?? ""
    @State private var showingNudgeNotice = false
    @State private var showingVerdict = false
    @State private var showingInvite = false
    @EnvironmentObject private var account: Account
    @AppStorage("gym_swift_demo_name") private var myName = ""

    private var challenge: DemoChallenge {
        let mine = DemoChallenge.all + DemoChallenge.upcoming
        return mine.first { $0.id == selectedID } ?? mine.first ?? .madrid
    }

    private var eyebrow: String {
        challenge.isUpcoming
            ? "\(GymRules.startLabel(daysUntilStart: challenge.startsIn)) · \(challenge.weeklyTarget) per week · \(challenge.durationWeeks) weeks"
            : "Week \(challenge.currentWeek) of \(challenge.durationWeeks) · \(challenge.weeklyTarget) per week"
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GymBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        HStack(alignment: .bottom) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(eyebrow)
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(GymPalette.muted)
                                Text(mode == .chat ? "The chat" : challenge.isUpcoming ? "The starting line" : "The race")
                                    .font(BrandType.display(36))
                                    .tracking(-1)
                                    .foregroundStyle(GymPalette.ink)
                            }
                            Spacer()
                            if challenge.canInvite {
                                Button { showingInvite = true } label: {
                                    Image(systemName: "person.badge.plus")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(GymPalette.ink)
                                        .frame(width: 44, height: 44)
                                        .gymGlass(in: Circle())
                                }
                                .accessibilityLabel("Invite friends to \(challenge.name)")
                            }
                        }
                        picker
                        Picker("View", selection: $mode) {
                            ForEach(RoundMode.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        if mode == .chat {
                            ChallengeChat(challenge: challenge)
                        } else if challenge.isUpcoming {
                            StartingLine(challenge: challenge, me: myName.isEmpty ? "Dani" : myName) {
                                showingInvite = true
                            }
                        } else {
                            if challenge.id == DemoChallenge.madrid.id {
                                verdictBanner
                            }
                            race
                            weekByWeek
                            rulesLink
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
                .refreshable { await account.refresh() }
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
        .fullScreenCover(isPresented: $showingVerdict) {
            VerdictView(round: .october)
        }
        .sheet(isPresented: $showingInvite) {
            InviteSheet(challenge: challenge, me: myName.isEmpty ? "Dani" : myName)
        }
        .alert("Nudges aren't available yet", isPresented: $showingNudgeNotice) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("No notification was sent.")
        }
    }

    private var verdictBanner: some View {
        let round = DemoMonthlyRound.october
        return Button { showingVerdict = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(GymPalette.accent)
                    .frame(width: 46, height: 46)
                    .background(GymPalette.raised, in: RoundedRectangle(cornerRadius: 13))
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(round.month) is over")
                        .font(BrandType.title(17))
                        .foregroundStyle(GymPalette.ink)
                    Text("\(round.winner) won · \(round.consequence)")
                        .font(.caption)
                        .foregroundStyle(GymPalette.muted)
                }
                Spacer(minLength: 8)
                Text("Verdict")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(GymPalette.background)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 34)
                    .background(GymPalette.ink, in: Capsule())
            }
            .padding(14)
            .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 20))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(GymPalette.line))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("See \(round.month)'s verdict")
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
                ForEach(DemoChallenge.all + DemoChallenge.upcoming) { item in
                    let selected = item.id == challenge.id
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
                    .accessibilityLabel(item.isUpcoming ? "\(item.name), \(GymRules.startLabel(daysUntilStart: item.startsIn).lowercased())" : item.name)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
        }
        .accessibilityLabel("Your challenges")
    }

    private var ranked: [DemoMember] {
        GymRules.ranked(challenge.members, target: challenge.weeklyTarget, weeks: challenge.currentWeek)
    }

    /// The first days of a round, before anyone has checked in: nobody is in danger yet.
    private var noOneYet: Bool { challenge.members.allSatisfy { $0.verifiedTotal == 0 } }

    private var race: some View {
        let members = ranked
        return GymCard {
            VStack(alignment: .leading, spacing: 4) {
                SectionHeader(title: challenge.stake, detail: "Goal 100%")
                    .padding(.bottom, 6)
                ForEach(Array(members.enumerated()), id: \.element.id) { index, member in
                    RaceLane(member: member,
                             percent: member.rate(target: challenge.weeklyTarget, weeks: challenge.currentWeek),
                             inDanger: !noOneYet && members.count > 1 && index == members.count - 1)
                }
                if noOneYet {
                    Label("Nobody has checked in yet. The first photo takes the lead.", systemImage: "flag")
                        .font(.footnote)
                        .foregroundStyle(GymPalette.muted)
                        .padding(.top, 8)
                } else if let last = members.last, members.count > 1 {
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
                    checkInPost(person: person, visit: visit, caption: caption, reactions: reactions, time: item.time,
                                photo: item.photo, avatarPath: item.avatarPath)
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
                             reactions: [DemoReaction], time: String,
                             photo: PhotoRef?, avatarPath: String?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                PersonAvatar(name: person, size: 36, photoPath: avatarPath)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(person) checked in · \(visit)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(GymPalette.ink)
                    Text(time)
                        .font(.caption)
                        .foregroundStyle(GymPalette.muted)
                }
            }
            // Sample posts have no real photo: a dim stand-in with the same stamp a check-in gets.
            RoundedRectangle(cornerRadius: 16)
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
                .clipShape(RoundedRectangle(cornerRadius: 16))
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
                    PersonAvatar(name: member.name, size: 34, photoPath: member.avatarPath)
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
        .toolbar(.hidden, for: .navigationBar)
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
                Text("Whoever finishes the round last pays, and posts a photo as proof in the chat.")
                    .font(.subheadline)
                    .foregroundStyle(GymPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(GymPalette.line))

            GymCard {
                VStack(alignment: .leading, spacing: 0) {
                    SectionHeader(title: "The deal", detail: "Same for everyone")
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

            Label("Everyone accepted these rules when they joined. They can't change mid-round; a rematch can change them.",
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
            ("calendar", "\(challenge.weeklyTarget) visits a week",
             "Monday to Sunday. Extra visits don't carry over to the next week."),
            ("clock", "\(challenge.durationWeeks) weeks",
             challenge.isUpcoming ? GymRules.startLabel(daysUntilStart: challenge.startsIn) + "."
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
                                            .fill(week.done >= week.target ? GymPalette.accent : GymPalette.ink)
                                            .frame(width: proxy.size.width * CGFloat(week.done) / CGFloat(max(week.target, 1)))
                                    }
                                }
                                .frame(height: 10)
                                Text("\(week.done)/\(week.target)")
                                    .font(.footnote.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(GymPalette.ink)
                                    .frame(width: 44, alignment: .trailing)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Week \(week.id): \(week.done) of \(week.target) visits as a crew")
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
                         : "This is the first round. Its verdict lands here when it ends.")
                        .font(.subheadline)
                        .foregroundStyle(GymPalette.muted)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(RoundedRectangle(cornerRadius: 16)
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
                outcome(name: round.winner, label: "Won", symbol: "crown.fill", tint: GymPalette.accent)
                outcome(name: round.payer, label: round.paid ? "Paid up ✓" : "Still owes", symbol: nil,
                        tint: round.paid ? GymPalette.muted : GymPalette.accent)
            }
            if round.hasVerdict {
                GlassAction(title: "See \(round.month)'s verdict", symbol: "arrow.right") { showingVerdict = true }
            }
        }
        .padding(16)
        .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(GymPalette.line))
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
                    .overlay(Circle().strokeBorder(GymPalette.accent, lineWidth: 3))
                    .padding(.top, 26)
                Image(systemName: "crown.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(GymPalette.accent)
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
                                .foregroundStyle(index == 0 ? GymPalette.accent : GymPalette.muted)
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
                                    .foregroundStyle(pays || index == 0 ? GymPalette.accent : GymPalette.muted)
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
                        .clipShape(RoundedRectangle(cornerRadius: 16))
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
            .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(GymPalette.line))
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
                .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(GymPalette.line))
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
    private let red = Color(light: 0xFF5A36, dark: 0xFF5A36)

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
        .background(ink, in: RoundedRectangle(cornerRadius: 22))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Story card: \(round.winner) wins \(round.month). \(round.consequence).")
    }
}

/// A challenge before its first day: when it starts, who is in, everyone lined up at zero,
/// and the rules everyone accepted. Visits only count from day one.
private struct StartingLine: View {
    let challenge: DemoChallenge
    let me: String
    let invite: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Label(GymRules.startLabel(daysUntilStart: challenge.startsIn).uppercased(), systemImage: "clock")
                    .font(.caption.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(GymPalette.accent)
                Text(challenge.startsIn == 1 ? "Day one is tomorrow." : "Day one is in \(challenge.startsIn) days.")
                    .font(BrandType.display(28))
                    .tracking(-0.6)
                    .foregroundStyle(GymPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Visits count from then. Your first check-in could put you in the lead.")
                    .font(.subheadline)
                    .foregroundStyle(GymPalette.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(GymPalette.surface, in: RoundedRectangle(cornerRadius: 22))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(GymPalette.line))

            GymCard {
                VStack(alignment: .leading, spacing: 4) {
                    SectionHeader(title: challenge.stake, detail: "Everyone at 0%")
                        .padding(.bottom, 6)
                    ForEach(challenge.members) { member in
                        RaceLane(member: member, percent: 0, inDanger: false)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 12) {
                CrewLobby(me: me,
                          others: challenge.members.filter { !$0.isMe },
                          openSeats: challenge.openSeats)
                GlassAction(title: "Invite friends", symbol: "person.badge.plus", action: invite)
            }

            GymCard {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "The rules", detail: "Locked once it starts")
                    rule("calendar", "\(challenge.weeklyTarget) visits a week, for \(challenge.durationWeeks) weeks")
                    rule("camera", "One photo per visit, taken on the spot")
                    rule("trophy", challenge.stake)
                }
            }
        }
    }

    private func rule(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).foregroundStyle(GymPalette.ink)
        } icon: {
            Image(systemName: symbol).foregroundStyle(GymPalette.accent)
        }
        .font(.subheadline)
    }
}
