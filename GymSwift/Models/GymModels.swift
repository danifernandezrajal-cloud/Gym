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

    static let madrid = DemoChallenge(
        id: "madrid", name: "Madrid Grind", currentWeek: 3, durationWeeks: 4,
        weeklyTarget: 4, stake: "Loser buys dinner",
        members: [
            .init(id: "willy", name: "Willy", weekCount: 4, verifiedTotal: 12),
            .init(id: "dani", name: "Dani", weekCount: 3, verifiedTotal: 11),
            .init(id: "lucas", name: "Lucas", weekCount: 2, verifiedTotal: 9),
            .init(id: "santi", name: "Santi", weekCount: 1, verifiedTotal: 7)
        ],
        posts: [
            .init(id: "willy-4", person: "Willy", visit: "4/4", time: "18 min ago", reactions: "4 cheers · 2 goats", caption: "Last one for the week. Who’s next?"),
            .init(id: "lucas-2", person: "Lucas", visit: "2/4", time: "Yesterday", reactions: "3 cheers", caption: "Made it in before work.")
        ]
    )

    static let earlyBirds = DemoChallenge(
        id: "early-birds", name: "Early Birds", currentWeek: 2, durationWeeks: 4,
        weeklyTarget: 3, stake: "Winner picks the next group outing",
        members: [
            .init(id: "dani", name: "Dani", weekCount: 3, verifiedTotal: 6),
            .init(id: "maria", name: "Maria", weekCount: 2, verifiedTotal: 5),
            .init(id: "alex", name: "Alex", weekCount: 1, verifiedTotal: 3)
        ],
        posts: []
    )

    static let all: [DemoChallenge] = [.madrid, .earlyBirds]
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
