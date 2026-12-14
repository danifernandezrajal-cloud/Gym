import Foundation

struct ChallengeDraft: Equatable {
    var name = ""
    var weeklyTarget = 4
    var durationWeeks = 4
    var stake = ""
    var stakeKind: StakeKind = .forfeit

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !stake.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && (3...6).contains(weeklyTarget)
            && [4, 6, 8, 12].contains(durationWeeks)
    }
}

enum StakeKind: String, CaseIterable, Identifiable {
    case reward = "Reward"
    case forfeit = "Forfeit"

    var id: String { rawValue }
}

struct DemoMember: Identifiable {
    let id: String
    let name: String
    let weekCount: Int
    let verifiedTotal: Int
    /// Verified visits per finished or current week, oldest first.
    var history: [Int] = []
    var wentToday = false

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

    /// The signed-in person in the sample data. Their visits count in every challenge they belong to.
    static let meID = "dani"

    var me: DemoMember? { members.first(where: \.isMe) }

    static let madrid = DemoChallenge(
        id: "madrid", name: "Madrid Grind", currentWeek: 3, durationWeeks: 4,
        weeklyTarget: 4, stake: "El último paga la cena",
        members: [
            .init(id: "willy", name: "Willy", weekCount: 4, verifiedTotal: 12, history: [4, 4, 4], wentToday: true),
            .init(id: "dani", name: "Dani", weekCount: 3, verifiedTotal: 11, history: [4, 4, 3]),
            .init(id: "lucas", name: "Lucas", weekCount: 2, verifiedTotal: 9, history: [4, 3, 2]),
            .init(id: "santi", name: "Santi", weekCount: 1, verifiedTotal: 7, history: [3, 3, 1])
        ],
        posts: [
            .init(id: "willy-4", person: "Willy", visit: "4/4", time: "Hace 18 min", reactions: "4 ánimos", caption: "La última de la semana. ¿Quién es el siguiente?"),
            .init(id: "lucas-2", person: "Lucas", visit: "2/4", time: "Ayer", reactions: "3 ánimos", caption: "Antes del curro.")
        ]
    )

    static let earlyBirds = DemoChallenge(
        id: "early-birds", name: "Early Birds", currentWeek: 2, durationWeeks: 4,
        weeklyTarget: 3, stake: "El ganador elige el próximo plan",
        members: [
            .init(id: "dani", name: "Dani", weekCount: 3, verifiedTotal: 6, history: [3, 3]),
            .init(id: "maria", name: "María", weekCount: 2, verifiedTotal: 5, history: [3, 2], wentToday: true),
            .init(id: "alex", name: "Álex", weekCount: 1, verifiedTotal: 3, history: [2, 1])
        ],
        posts: []
    )

    static let all: [DemoChallenge] = [.madrid, .earlyBirds]
}

/// One day of the signed-in person's sample week. Visits belong to the person, not to a
/// challenge, so the same week is shown once and counts in every challenge.
struct DemoDay: Identifiable {
    enum Mark { case visited, rest, today, upcoming }
    let id: Int
    let label: String
    let mark: Mark

    static let sampleWeek: [DemoDay] = [
        .init(id: 0, label: "L", mark: .visited),
        .init(id: 1, label: "M", mark: .rest),
        .init(id: 2, label: "X", mark: .visited),
        .init(id: 3, label: "J", mark: .rest),
        .init(id: 4, label: "V", mark: .visited),
        .init(id: 5, label: "S", mark: .today),
        .init(id: 6, label: "D", mark: .upcoming)
    ]
    static let daysLeft = 2
}

struct DemoMonthlyRound {
    let month: String
    let winner: String
    let verifiedVisits: Int
    let targetVisits: Int
    let consequence: String

    static let october = DemoMonthlyRound(
        month: "October", winner: "Willy", verifiedVisits: 12,
        targetVisits: 12, consequence: "Santi buys dinner"
    )
    static let september = DemoMonthlyRound(
        month: "September", winner: "Dani", verifiedVisits: 11,
        targetVisits: 12, consequence: "Winner picks the next outing"
    )
}

enum GymRules {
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

    /// Visits still needed this week; never negative.
    static func remaining(weekCount: Int, target: Int) -> Int {
        max(0, target - max(0, weekCount))
    }

    /// The challenge where the signed-in person is furthest from this week's target.
    /// Returns nil when every weekly target is already met. Ties keep the original order.
    static func mostUrgent(_ challenges: [DemoChallenge]) -> DemoChallenge? {
        var best: (challenge: DemoChallenge, missing: Int)?
        for challenge in challenges {
            guard let me = challenge.me else { continue }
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
