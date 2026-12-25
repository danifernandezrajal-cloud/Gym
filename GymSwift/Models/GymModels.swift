import Foundation

struct ChallengeDraft: Equatable {
    var name = ""
    /// 3 to 6 visits a week, or `GymRules.noGoal`: no weekly goal, whoever goes most wins.
    var weeklyTarget = 4
    var durationWeeks = 4
    var stake = Stake()
    /// The day it starts, at midnight on this iPhone: today up to 60 days ahead. If nobody else
    /// is in by then, it waits and starts the day a friend joins.
    var startDay = Calendar.current.startOfDay(for: .now)

    /// "yyyy-MM-dd" in this iPhone's calendar, as the server takes it.
    var startDayText: String {
        let parts = Calendar.current.dateComponents([.year, .month, .day], from: startDay)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !stake.isEmpty
            && ((3...6).contains(weeklyTarget) || weeklyTarget == GymRules.noGoal)
            && [4, 6, 8, 12].contains(durationWeeks)
    }
}

/// What the winner gets, what last place owes, or both.
struct Stake: Equatable {
    var winner = ""
    var loser = ""

    var trimmed: Stake {
        Stake(winner: winner.trimmingCharacters(in: .whitespacesAndNewlines),
              loser: loser.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    var isEmpty: Bool { trimmed == Stake() }

    /// As one sentence, the same the server writes in `create_challenge`.
    var text: String {
        let clean = trimmed
        return [clean.winner.isEmpty ? nil : "Winner: \(clean.winner)",
                clean.loser.isEmpty ? nil : "Last place: \(clean.loser)"].compactMap { $0 }.joined(separator: " · ")
    }
}

struct DemoMember: Identifiable {
    let id: String
    let name: String
    let weekCount: Int
    let verifiedTotal: Int
    /// Verified visits per finished or current week, oldest first.
    var history: [Int] = []
    var wentToday = false
    /// Days of this week they went, counted from the week's first day (0 to 6).
    var weekdays: Set<Int> = []
    var avatarPath: String?

    var isMe: Bool { id == DemoChallenge.meID }

    func rate(target: Int, weeks: Int) -> Int {
        GymRules.completionPercent(verified: verifiedTotal, target: target, weeks: weeks)
    }
}

struct DemoPost: Identifiable {
    let id: String
    let person: String
    let visit: String
    let time: String
    let reactions: String
    let caption: String
    var photo: PhotoRef?
    var avatarPath: String?
    var date: Date?
}

/// One entry in a challenge's chat. Every check-in photo is posted to the chat of each
/// challenge the person is in; the game itself posts short system notes.
struct DemoChatItem: Identifiable {
    enum Kind {
        case checkIn(person: String, visit: String, caption: String, reactions: [DemoReaction])
        case message(person: String, text: String)
        case system(text: String, symbol: String, alert: Bool)
    }
    let id: String
    let time: String
    let kind: Kind
    /// Only real check-ins have a photo.
    var photo: PhotoRef?
    var avatarPath: String?
    var isMine = false
    /// Whose check-in this is, so a person's card can show their photos.
    var memberID: String? = nil
}

/// What can be reported; the server knows them by these names.
enum ReportKind: String {
    case message, photo, person
}

enum ReportReason: String, CaseIterable, Identifiable {
    case abusive, sexual, spam, other
    var id: String { rawValue }

    var label: String {
        switch self {
        case .abusive: "Abusive or hateful"
        case .sexual: "Nudity or sexual"
        case .spam: "Spam"
        case .other: "Something else"
        }
    }
}

/// The ready-made lines a nudge can carry. The server knows them by key and posts them in the chat.
enum NudgeLine: String, CaseIterable, Identifiable {
    case membership, dinner, sneakers, treadmill, losers, now
    case couch, wallet, ghost, rain, proof, mirror, crown, snail, series, clock, believe, grandma, bag, alarm

    var id: String { rawValue }

    /// Read after the friend's name: "Carla, your gym membership misses you 🥲".
    var text: String {
        switch self {
        case .membership: "your gym membership misses you 🥲"
        case .dinner: "the dinner bill is getting closer 🍽️"
        case .sneakers: "your sneakers filed a missing person report 👟"
        case .treadmill: "even the treadmill is asking about you"
        case .losers: "we're saving you a seat at the losers' table 😂"
        case .now: "gym. Now. No excuses 💪"
        case .couch: "the couch called, it wants a break from you 🛋️"
        case .wallet: "your wallet is getting nervous 💸"
        case .ghost: "are you a ghost? Nobody's seen you at the gym 👻"
        case .rain: "it doesn't rain inside the gym ☔"
        case .proof: "we need proof you still exist 📸"
        case .mirror: "the gym mirror forgot your face 🪞"
        case .crown: "the crown isn't going to win itself 👑"
        case .snail: "a snail just passed you in the standings 🐌"
        case .series: "your series can wait, the gym can't 📺"
        case .clock: "the week isn't over yet. Move it ⏳"
        case .believe: "we believe in you. A little. Go 🙌"
        case .grandma: "my grandma has more visits than you 👵"
        case .bag: "your gym bag is collecting dust 🎒"
        case .alarm: "set an alarm. Any alarm ⏰"
        }
    }

    /// On its own, as a choice.
    var label: String { text.prefix(1).uppercased() + text.dropFirst() }
}

struct DemoReaction: Identifiable {
    /// The server accepts only these.
    static let choices = ["💪", "🔥", "👏", "😂", "🤨"]
    let emoji: String
    let count: Int
    var mine = false
    var id: String { emoji }
}

/// How a real round ended. The server decides who won and who pays; ties share the place.
struct DemoResult {
    struct Row: Identifiable {
        let member: DemoMember
        let visits: Int
        let won: Bool
        let pays: Bool
        var id: String { member.id }
    }
    let rows: [Row]
    /// Visits a perfect round adds up to.
    let goal: Int
    /// Empty for challenges made before the stake had two parts: those only have its sentence.
    var stake = Stake()

    /// What this row's person gets or owes.
    func stake(for row: Row) -> String? {
        let text = row.won ? stake.winner : row.pays ? stake.loser : ""
        return text.isEmpty ? nil : text
    }

    var winners: [DemoMember] { rows.filter(\.won).map(\.member) }
    var headline: String {
        if winners.isEmpty { return "It's a draw." }
        if winners.count == 1 { return winners[0].isMe ? "You win." : "\(winners[0].name) wins." }
        return "\(winners.map { $0.isMe ? "You" : $0.name }.formatted(.list(type: .and).locale(Locale(identifier: "en")))) win."
    }
}

struct DemoChallenge: Identifiable {
    let id: String
    let name: String
    let currentWeek: Int
    let durationWeeks: Int
    let weeklyTarget: Int
    let stake: String
    let members: [DemoMember]
    let posts: [DemoPost]
    var chat: [DemoChatItem] = []
    /// Finished rounds, newest first.
    var pastRounds: [DemoPastRound] = []
    /// Days until the round starts; 0 once it is running. Visits only count from the start.
    var startsIn = 0
    /// Its day has come but nobody else is in yet: it starts the day a friend joins.
    var waitingForFriend = false
    /// Weekday its weeks begin on, 0 for Monday: weeks run 7 days from the start day.
    var firstWeekday = 0
    /// Days into the current week, 0 on its first day.
    var dayInWeek = 0
    /// Seats still open for invited friends.
    var openSeats = 0
    /// The server's invite code; nil in the example data.
    var code: String?
    /// Days of this week the person went, 0 for its first day. Only real challenges fill it.
    var myWeekdays: Set<Int> = []
    /// Whoever creates a challenge cancels it instead of leaving.
    var createdByMe = false
    /// Set once the round is over.
    var result: DemoResult?
    var rematchCode: String?
    /// The crew's photo, which only the creator sets. Nil in the example data.
    var photoPath: String?
    /// When the last day is over, in the challenge's timezone. Nil in the example data.
    var endsAt: Date?

    /// Where the countdown runs to. Example data has no dates, so it ends 2 days into its last week.
    var countdownEnd: Date {
        if let endsAt { return endsAt }
        let days = (durationWeeks - currentWeek) * 7 + 2
        let today = Calendar.current.startOfDay(for: .now)
        return Calendar.current.date(byAdding: .day, value: days, to: today) ?? today
    }

    /// False when there is no weekly goal and whoever goes most wins.
    var hasGoal: Bool { GymRules.hasGoal(weeklyTarget) }

    /// Nobody joins a real challenge once it starts.
    var canInvite: Bool { code == nil || isUpcoming }

    var isUpcoming: Bool { startsIn > 0 || waitingForFriend }

    /// "Starts tomorrow", "Starts in 3 days", or "Starts when a friend joins".
    var startLabel: String {
        waitingForFriend ? "Starts when a friend joins" : GymRules.startLabel(daysUntilStart: startsIn)
    }

    /// Its creator can start a real one early, once a friend is in.
    var canStartNow: Bool { createdByMe && code != nil && isUpcoming && members.count >= 2 }

    /// The signed-in person in the sample data. Their visits count in every challenge they belong to.
    static let meID = "dani"

    var me: DemoMember? { members.first(where: \.isMe) }

    static let madrid = DemoChallenge(
        id: "madrid", name: "Madrid Grind", currentWeek: 3, durationWeeks: 4,
        weeklyTarget: 4, stake: "Loser buys dinner",
        members: [
            .init(id: "willy", name: "Willy", weekCount: 4, verifiedTotal: 12, history: [4, 4, 4], wentToday: true),
            .init(id: "dani", name: "Dani", weekCount: 3, verifiedTotal: 11, history: [4, 4, 3]),
            .init(id: "lucas", name: "Lucas", weekCount: 2, verifiedTotal: 9, history: [4, 3, 2]),
            .init(id: "santi", name: "Santi", weekCount: 1, verifiedTotal: 7, history: [3, 3, 1])
        ],
        posts: [
            .init(id: "willy-4", person: "Willy", visit: "4/4", time: "18 min ago", reactions: "4 cheers", caption: "Last one for the week. Who’s next?"),
            .init(id: "lucas-2", person: "Lucas", visit: "2/4", time: "Yesterday", reactions: "3 cheers", caption: "Made it in before work.")
        ],
        chat: [
            .init(id: "m1", time: "Monday", kind: .system(text: "Week 3 started · 4 visits each", symbol: "flag.checkered", alert: false)),
            .init(id: "m2", time: "Yesterday 7:42", kind: .checkIn(person: "Lucas", visit: "2/4", caption: "Made it in before work.",
                                                              reactions: [.init(emoji: "💪", count: 3)])),
            .init(id: "m3", time: "Yesterday 21:10", kind: .message(person: "Santi", text: "Tomorrow for sure 😅")),
            .init(id: "m4", time: "18 min ago", kind: .checkIn(person: "Willy", visit: "4/4", caption: "Last one for the week. Who’s next?",
                                                          reactions: [.init(emoji: "💪", count: 4), .init(emoji: "🔥", count: 2),
                                                                      .init(emoji: "🤨", count: 1)])),
            .init(id: "m5", time: "15 min ago", kind: .system(text: "Santi is in the danger zone: 3 visits to go", symbol: "exclamationmark.triangle", alert: true)),
            .init(id: "m6", time: "12 min ago", kind: .message(person: "Lucas", text: "Santi, see you there at 7?"))
        ],
        pastRounds: [
            .init(id: "2025-10", month: "October", winner: "Willy", payer: "Santi", stake: "Loser buys dinner", paid: false, hasVerdict: true),
            .init(id: "2025-09", month: "September", winner: "Dani", payer: "Lucas", stake: "Loser buys coffee for a week", paid: true, hasVerdict: false)
        ]
    )

    static let earlyBirds = DemoChallenge(
        id: "early-birds", name: "Early Birds", currentWeek: 2, durationWeeks: 4,
        weeklyTarget: 3, stake: "Winner picks the next group outing",
        members: [
            .init(id: "dani", name: "Dani", weekCount: 3, verifiedTotal: 6, history: [3, 3]),
            .init(id: "maria", name: "Maria", weekCount: 2, verifiedTotal: 5, history: [3, 2], wentToday: true),
            .init(id: "alex", name: "Alex", weekCount: 1, verifiedTotal: 3, history: [2, 1])
        ],
        posts: [],
        chat: [
            .init(id: "e1", time: "Monday", kind: .system(text: "Week 2 started · 3 visits each", symbol: "flag.checkered", alert: false)),
            .init(id: "e2", time: "This morning", kind: .checkIn(person: "Maria", visit: "2/3", caption: "6:45 and done.",
                                                            reactions: [.init(emoji: "💪", count: 2), .init(emoji: "☀️", count: 1)])),
            .init(id: "e3", time: "This morning", kind: .message(person: "Alex", text: "Respect. I’m going tonight."))
        ]
    )

    /// A challenge just created, before its first day: the starting line.
    static let morningCrew = DemoChallenge(
        id: "morning-crew", name: "Morning Crew", currentWeek: 0, durationWeeks: 6,
        weeklyTarget: 3, stake: "Loser buys coffee for a week",
        members: [
            .init(id: "dani", name: "Dani", weekCount: 0, verifiedTotal: 0),
            .init(id: "ana", name: "Ana", weekCount: 0, verifiedTotal: 0)
        ],
        posts: [],
        chat: [
            .init(id: "c1", time: "Yesterday", kind: .system(text: "Dani created Morning Crew · 3 visits a week", symbol: "sparkles", alert: false)),
            .init(id: "c2", time: "Yesterday", kind: .system(text: "Ana is in", symbol: "person.badge.plus", alert: false)),
            .init(id: "c3", time: "Yesterday", kind: .message(person: "Ana", text: "Coffee's on whoever loses ☕️ See you Monday")),
            .init(id: "c4", time: "Today", kind: .system(text: "Starts tomorrow. The first photo takes the lead.", symbol: "flag", alert: false))
        ],
        startsIn: 1,
        openSeats: 2
    )

    static let sampleActive: [DemoChallenge] = [.madrid, .earlyBirds]
    static let sampleUpcoming: [DemoChallenge] = [.morningCrew]

    /// The signed-in person's real challenges, set by `Account`; nil shows the example data.
    static var live: [DemoChallenge]?

    /// True when there is no example history to show: real accounts, or once the person created
    /// their own challenge on this iPhone.
    static var startedFresh: Bool { live != nil || LocalChallenge.load() != nil }

    /// Running challenges: visits count in all of them.
    static var all: [DemoChallenge] {
        live?.filter { !$0.isUpcoming && $0.result == nil } ?? (startedFresh ? [] : sampleActive)
    }

    /// Whether a visit today would still count somewhere. Example data always has room for one more.
    static var canCheckIn: Bool {
        live == nil ? !all.isEmpty : all.contains { $0.me?.wentToday == false }
    }

    /// Real rounds that ended recently, newest first.
    static var finished: [DemoChallenge] { live?.filter { $0.result != nil }.reversed() ?? [] }

    /// Created but not started yet: visits don't count there until day one.
    static var upcoming: [DemoChallenge] {
        if let live { return live.filter(\.isUpcoming) }
        if let local = LocalChallenge.load() {
            let me = UserDefaults.standard.string(forKey: "gym_swift_demo_name") ?? ""
            return [local.challenge(me: me.isEmpty ? "You" : me)]
        }
        return sampleUpcoming
    }
}

/// A challenge the person created on this iPhone, before accounts exist. It is kept locally only,
/// starts on the next Monday, and has just its creator until friends can really join.
struct LocalChallenge: Codable, Equatable {
    var name: String
    var weeklyTarget: Int
    var durationWeeks: Int
    var stake: String
    var createdAt: Date

    static let key = "gym_swift_created_challenge"

    init(draft: ChallengeDraft, createdAt: Date = .now) {
        name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
        weeklyTarget = draft.weeklyTarget
        durationWeeks = draft.durationWeeks
        stake = draft.stake.text
        self.createdAt = createdAt
    }

    static func load(from defaults: UserDefaults = .standard) -> LocalChallenge? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(LocalChallenge.self, from: data)
    }

    func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) { defaults.set(data, forKey: Self.key) }
    }

    static func remove(from defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key)
    }

    func challenge(me: String, now: Date = .now, calendar: Calendar = .current) -> DemoChallenge {
        let startsIn = GymRules.daysUntilNextMonday(from: now, calendar: calendar)
        return DemoChallenge(
            id: "mine", name: name, currentWeek: 0, durationWeeks: durationWeeks,
            weeklyTarget: weeklyTarget, stake: stake,
            members: [.init(id: DemoChallenge.meID, name: me, weekCount: 0, verifiedTotal: 0)],
            posts: [],
            chat: [
                .init(id: "l1", time: "Today", kind: .system(text: "You created \(name) · \(GymRules.goalText(weeklyTarget))", symbol: "sparkles", alert: false)),
                .init(id: "l2", time: "Today", kind: .system(text: "Invite your crew. Their check-ins and messages land here.", symbol: "person.badge.plus", alert: false))
            ],
            startsIn: startsIn,
            openSeats: 3
        )
    }
}

/// A finished round in a challenge's history.
struct DemoPastRound: Identifiable {
    let id: String
    let month: String
    let winner: String
    let payer: String
    let stake: String
    let paid: Bool
    let hasVerdict: Bool
}

/// The whole crew's visits in one week of the round, against what everyone needed together.
struct TeamWeek: Identifiable, Equatable {
    let id: Int
    let done: Int
    let target: Int
}

/// One day of the signed-in person's sample week. Visits belong to the person, not to a
/// challenge, so the same week is shown once and counts in every challenge.
struct DemoDay: Identifiable {
    enum Mark { case visited, rest, today, upcoming }
    let id: Int
    let label: String
    let mark: Mark

    static let sampleWeek: [DemoDay] = [
        .init(id: 0, label: "M", mark: .visited),
        .init(id: 1, label: "T", mark: .rest),
        .init(id: 2, label: "W", mark: .visited),
        .init(id: 3, label: "T", mark: .rest),
        .init(id: 4, label: "F", mark: .visited),
        .init(id: 5, label: "S", mark: .today),
        .init(id: 6, label: "S", mark: .upcoming)
    ]

    /// This week of the challenge that needs the person most, from its first day. Weeks run
    /// 7 days from each challenge's start, so they can begin on any weekday.
    static var week: [DemoDay] {
        guard DemoChallenge.live != nil else { return sampleWeek }
        let current = shown
        let today = current?.dayInWeek ?? todayIndex
        let first = current?.firstWeekday ?? 0
        let visited = current?.myWeekdays ?? []
        return (0..<7).map { day in
            .init(id: day, label: sampleWeek[(first + day) % 7].label,
                  mark: visited.contains(day) ? .visited : day < today ? .rest : day == today ? .today : .upcoming)
        }
    }

    /// One person's current week in a challenge, from its first day.
    static func week(of member: DemoMember, in challenge: DemoChallenge) -> [DemoDay] {
        // Example data has no days: the visits so far fill this week's first days.
        let today = DemoChallenge.live == nil ? 5 : challenge.dayInWeek
        let first = DemoChallenge.live == nil ? 0 : challenge.firstWeekday
        let went = DemoChallenge.live == nil ? Set(0..<min(member.weekCount, today + 1)) : member.weekdays
        return (0..<7).map { day in
            .init(id: day, label: sampleWeek[(first + day) % 7].label,
                  mark: went.contains(day) ? .visited : day < today ? .rest : day == today ? .today : .upcoming)
        }
    }

    /// Days left this week, counting today.
    static var daysLeft: Int { DemoChallenge.live == nil ? 2 : 7 - (shown?.dayInWeek ?? todayIndex) }

    private static var shown: DemoChallenge? {
        GymRules.mostUrgent(DemoChallenge.all) ?? DemoChallenge.all.first
    }

    private static var todayIndex: Int {
        (Calendar(identifier: .gregorian).component(.weekday, from: .now) + 5) % 7
    }
}

struct DemoStanding: Identifiable {
    let id: String
    let name: String
    let visits: Int

    var isMe: Bool { id == DemoChallenge.meID }
}

/// A finished monthly round: the final table, the stake that was on the line and who pays it.
struct DemoMonthlyRound {
    let month: String
    let winner: String
    let verifiedVisits: Int
    let targetVisits: Int
    let consequence: String
    var challengeName = "Madrid Grind"
    var stake = "Loser buys dinner"
    var nextMonth = "November"
    var standings: [DemoStanding] = []

    static let october = DemoMonthlyRound(
        month: "October", winner: "Willy", verifiedVisits: 12,
        targetVisits: 12, consequence: "Santi buys dinner",
        standings: [
            .init(id: "willy", name: "Willy", visits: 12),
            .init(id: "dani", name: "Dani", visits: 11),
            .init(id: "lucas", name: "Lucas", visits: 9),
            .init(id: "santi", name: "Santi", visits: 7)
        ]
    )
    static let september = DemoMonthlyRound(
        month: "September", winner: "Dani", verifiedVisits: 11,
        targetVisits: 12, consequence: "Winner picks the next outing"
    )

    /// Stake ideas offered for the rematch. Social only: no money.
    static let stakeIdeas = [
        "Loser buys dinner",
        "Loser buys coffee for a week",
        "Winner picks the next outing",
        "Loser posts the winner's pick as profile photo"
    ]
}

struct CheckInOutcome: Identifiable, Equatable {
    let id: String
    let name: String
    let before: Int
    let after: Int
    let target: Int

    /// Without a weekly goal there is no week to complete.
    var completesWeek: Bool { GymRules.hasGoal(target) && before < target && after >= target }
    var wasAlreadyDone: Bool { GymRules.hasGoal(target) && before >= target }
}

enum GymRules {
    /// The weekly target of a challenge with no weekly goal, where whoever goes most wins. One
    /// visit a day counts, so 7 a week never caps anything. The server stores it as no target.
    static let noGoal = 7

    static func hasGoal(_ weeklyTarget: Int) -> Bool { weeklyTarget < noGoal }

    /// "4 visits a week", or "Most visits wins" when there is no weekly goal.
    static func goalText(_ weeklyTarget: Int) -> String {
        hasGoal(weeklyTarget) ? "\(weeklyTarget) visits a week" : "Most visits wins"
    }

    /// "4 per week", or "No weekly goal".
    static func perWeek(_ weeklyTarget: Int) -> String {
        hasGoal(weeklyTarget) ? "\(weeklyTarget) per week" : "No weekly goal"
    }

    /// A short, readable invite code from the challenge name: up to six letters A–Z, then two digits.
    /// Placeholder until the server issues real, unguessable codes.
    static func inviteCode(for name: String) -> String {
        let letters = String(name.uppercased().unicodeScalars
            .filter { (65...90).contains($0.value) }
            .prefix(6)
            .map(Character.init))
        let digits = name.unicodeScalars.reduce(0) { $0 + Int($1.value) } % 90 + 10
        return (letters.isEmpty ? "CREW" : letters) + String(digits)
    }

    static func completionPercent(verified: Int, target: Int, weeks: Int) -> Int {
        guard target > 0, weeks > 0 else { return 0 }
        let required = target * weeks
        return Int((Double(min(max(verified, 0), required)) / Double(required) * 100).rounded())
    }

    static func ranked(_ members: [DemoMember], target: Int, weeks: Int) -> [DemoMember] {
        members.sorted {
            let left = $0.rate(target: target, weeks: weeks)
            let right = $1.rate(target: target, weeks: weeks)
            if left != right { return left > right }
            if $0.verifiedTotal != $1.verifiedTotal { return $0.verifiedTotal > $1.verifiedTotal }
            return $0.id < $1.id
        }
    }

    /// Who is last right now. Ties share the place, as they do in the final result; when everyone
    /// is level nobody is in danger.
    static func inDanger(_ members: [DemoMember]) -> [DemoMember] {
        guard let least = members.map(\.verifiedTotal).min(),
              let most = members.map(\.verifiedTotal).max(), least < most else { return [] }
        return members.filter { $0.verifiedTotal == least }
    }

    /// Who is first right now. Ties share the place; when everyone is level nobody leads.
    static func leading(_ members: [DemoMember]) -> [DemoMember] {
        guard let least = members.map(\.verifiedTotal).min(),
              let most = members.map(\.verifiedTotal).max(), least < most else { return [] }
        return members.filter { $0.verifiedTotal == most }
    }

    /// 1 for the most visits. People with the same visits get the same number: 1, 1, 3.
    static func place(of member: DemoMember, in members: [DemoMember]) -> Int {
        1 + members.filter { $0.verifiedTotal > member.verifiedTotal }.count
    }

    /// Final table of a round: most verified visits first; ties keep a stable order by id.
    static func finalStandings(_ standings: [DemoStanding]) -> [DemoStanding] {
        standings.sorted {
            if $0.visits != $1.visits { return $0.visits > $1.visits }
            return $0.id < $1.id
        }
    }

    /// What one more visit today does in each challenge: the week count before and after,
    /// capped at the target, and whether that visit completes the week.
    static func checkInOutcome(_ challenges: [DemoChallenge]) -> [CheckInOutcome] {
        challenges.compactMap { challenge in
            guard let me = challenge.me else { return nil }
            let before = min(max(me.weekCount, 0), challenge.weeklyTarget)
            let after = min(before + 1, challenge.weeklyTarget)
            return CheckInOutcome(id: challenge.id, name: challenge.name, before: before,
                                  after: after, target: challenge.weeklyTarget)
        }
    }

    /// Visits still needed this week; never negative.
    static func remaining(weekCount: Int, target: Int) -> Int {
        max(0, target - max(0, weekCount))
    }

    /// "Starts tomorrow", "Starts in 3 days", or "Started".
    static func startLabel(daysUntilStart days: Int) -> String {
        switch days {
        case ...0: return "Started"
        case 1: return "Starts tomorrow"
        default: return "Starts in \(days) days"
        }
    }

    /// The crew's combined visits for each week played so far, capped per person at the target.
    /// One person's round so far, for their card: visits per week, capped at the goal like the score.
    struct MemberStats: Equatable {
        /// Visits each week so far, oldest first; the last one is the current week.
        let weeks: [Int]
        let total: Int
        let bestWeek: Int
        /// Weeks that reached the goal, the current one included once it's reached. Nil without a goal.
        let weeksOnGoal: Int?
    }

    static func memberStats(_ member: DemoMember, target: Int, currentWeek: Int) -> MemberStats {
        let weeks = (0..<max(currentWeek, 0)).map { $0 < member.history.count ? member.history[$0] : 0 }
        return MemberStats(
            weeks: weeks,
            total: member.verifiedTotal,
            bestWeek: weeks.max() ?? 0,
            weeksOnGoal: hasGoal(target) ? weeks.filter { $0 >= target }.count : nil)
    }

    static func teamWeeks(_ challenge: DemoChallenge) -> [TeamWeek] {
        guard challenge.currentWeek > 0 else { return [] }
        return (0..<challenge.currentWeek).map { week in
            let done = challenge.members.reduce(0) { total, member in
                total + min(week < member.history.count ? member.history[week] : 0, challenge.weeklyTarget)
            }
            return TeamWeek(id: week + 1, done: done, target: challenge.weeklyTarget * challenge.members.count)
        }
    }

    /// Whether a time of day (minutes after midnight) falls in quiet hours. Quiet hours can run
    /// past midnight (23:00 to 08:00); equal start and end means no quiet hours.
    static func isQuiet(minute: Int, from start: Int, to end: Int) -> Bool {
        guard start != end else { return false }
        return start < end ? (start..<end).contains(minute) : (minute >= start || minute < end)
    }

    /// "23:00" from minutes after midnight.
    static func clock(_ minutes: Int) -> String {
        let m = ((minutes % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", m / 60, m % 60)
    }

    /// Days from `date` to the next Monday, when a new challenge starts: 1 to 7 (a Monday gets 7).
    static func daysUntilNextMonday(from date: Date, calendar: Calendar) -> Int {
        let weekday = calendar.component(.weekday, from: date) // 1 Sunday … 2 Monday … 7 Saturday
        let days = (2 - weekday + 7) % 7
        return days == 0 ? 7 : days
    }

    /// The challenge where the signed-in person is furthest from this week's target.
    /// Returns nil when every weekly target is already met. Ties keep the original order.
    static func mostUrgent(_ challenges: [DemoChallenge]) -> DemoChallenge? {
        var best: (challenge: DemoChallenge, missing: Int)?
        for challenge in challenges {
            guard let me = challenge.me, challenge.hasGoal else { continue }
            let missing = remaining(weekCount: me.weekCount, target: challenge.weeklyTarget)
            if missing > 0, missing > (best?.missing ?? 0) {
                best = (challenge, missing)
            }
        }
        return best?.challenge
    }

    /// Everyone the signed-in person competes with, across all challenges, each listed once.
    static func friends(in challenges: [DemoChallenge]) -> [DemoMember] {
        var seen = Set<String>()
        var result: [DemoMember] = []
        for member in challenges.flatMap(\.members) where !member.isMe && seen.insert(member.id).inserted {
            result.append(member)
        }
        return result
    }

    static func weekIndex(start: Date, instant: Date, timezone: TimeZone, durationWeeks: Int) -> Int? {
        guard durationWeeks > 0 else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timezone
        let startDay = calendar.startOfDay(for: start)
        let currentDay = calendar.startOfDay(for: instant)
        guard let days = calendar.dateComponents([.day], from: startDay, to: currentDay).day else { return nil }
        let index = days / 7
        return days >= 0 && index < durationWeeks ? index : nil
    }
}
