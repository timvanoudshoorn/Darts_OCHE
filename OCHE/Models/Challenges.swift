import Foundation

// Daily and weekly challenges.
//
// Nothing here is stored. What is asked follows from the date (the same for
// everyone on the phone), and how far a player is follows from the saved
// matches. So undoing a match, deleting one or restoring a backup keeps XP,
// ranks and trophies right without any bookkeeping.

enum ChallengePeriod: String, Hashable {
    case daily, weekly
}

/// What a challenge counts, per player.
enum ChallengeMetric: Hashable {
    case matches        // games played
    case wins           // games won
    case modes          // different games played
    case darts          // darts thrown
    case trebles
    case doubles
    case bulls
    case bestVisit      // most points in one visit (301/501, Count-Up)
    case bestCheckout   // highest finish in 301/501
    case bestScore      // best score in one game of `mode`
    case featuredDays   // days the daily game was played
}

struct Challenge: Identifiable, Hashable {
    var id: String = ""
    var period: ChallengePeriod = .daily
    var title: String
    var detail: String
    var icon: String
    var metric: ChallengeMetric
    /// Only games of this mode count.
    var mode: GameMode? = nil
    /// Only games against other people count (not alone, not against the computer).
    var versus = false
    /// The daily game: only games started from the daily screen count.
    var featured = false
    /// Values to reach, lowest first. More than one makes bronze, silver, gold.
    var targets: [Int]
    /// XP for reaching each target.
    var rewards: [Int]
}

/// One match, seen from the seat of one player.
struct ChallengeMatch {
    var date: Date
    var mode: GameMode
    var versus: Bool
    var won: Bool
    var isDaily: Bool
    var seat: Int
    var log: [DartLogEntry]
    var mine: [DartLogEntry]
}

extension ChallengeMatch {
    init?(record: MatchRecord, playerKey: String) {
        guard let seat = record.playerNames.firstIndex(where: { PlayerName.key($0) == playerKey }) else { return nil }
        let log = record.dartLog
        let botKey = PlayerName.key(DartBot.name)
        let people = record.playerNames.filter { PlayerName.key($0) != botKey }.count
        self.init(
            date: record.date, mode: record.mode, versus: people > 1,
            won: record.playerNames.count > 1 && log.winningSeats(winner: record.winnerIndex).contains(seat),
            isDaily: record.dailyKey != nil, seat: seat, log: log,
            mine: log.filter { $0.playerIndex == seat }
        )
    }
}

struct ChallengeProgress: Identifiable {
    var challenge: Challenge
    var value: Int

    var id: String { challenge.id }
    /// How many of the targets are reached.
    var reached: Int { challenge.targets.filter { value >= $0 }.count }
    var isDone: Bool { reached == challenge.targets.count }
    var earned: Int { challenge.rewards.prefix(reached).reduce(0, +) }
    var nextTarget: Int { challenge.targets.first { value < $0 } ?? challenge.targets.last ?? 1 }
    var fraction: Double { isDone ? 1 : min(1, Double(value) / Double(max(1, nextTarget))) }
}

extension Challenge {
    func progress(in matches: [ChallengeMatch]) -> ChallengeProgress {
        let pool = matches.filter {
            (mode == nil || $0.mode == mode) && (!versus || $0.versus) && (!featured || $0.isDaily)
        }

        func count(_ keep: (Dart) -> Bool) -> Int {
            pool.reduce(0) { $0 + $1.mine.filter { keep($0.dart) }.count }
        }

        let value: Int
        switch metric {
        case .matches:
            value = pool.count
        case .wins:
            value = pool.filter(\.won).count
        case .modes:
            value = Set(pool.map(\.mode)).count
        case .darts:
            value = pool.reduce(0) { $0 + $1.mine.count }
        case .trebles:
            value = count { $0.multiplier == .triple && !$0.isMiss }
        case .doubles:
            value = count { $0.isDouble }
        case .bulls:
            value = count { $0.isBull }
        case .bestVisit:
            var best = 0
            for match in pool where match.mode == .standard || match.mode == .countUp {
                for turn in match.log.groupedByTurn(playerIndex: match.seat) where !turn.darts.contains(where: \.isBust) {
                    best = max(best, turn.darts.reduce(0) { $0 + $1.dart.points })
                }
            }
            value = best
        case .bestCheckout:
            value = pool.filter { $0.mode == .standard }
                .map { MatchStatistics.compute(from: $0.log, playerIndex: $0.seat).highestCheckout }
                .max() ?? 0
        case .bestScore:
            value = pool.map { DailyChallenge.score(mode: $0.mode, log: $0.log, player: $0.seat) }.max() ?? 0
        case .featuredDays:
            value = Set(pool.filter(\.isDaily).map { Calendar.current.startOfDay(for: $0.date) }).count
        }
        return ChallengeProgress(challenge: self, value: value)
    }
}

/// The player's standing: XP, rank and trophies, plus today's and this week's
/// challenges with their progress.
struct ChallengeBoard {
    var today: [ChallengeProgress] = []
    var week: [ChallengeProgress] = []
    var totalXP = 0
    /// Days on which every daily challenge was done, and weeks likewise.
    var clearedDays = 0
    var clearedWeeks = 0
    var todayCleared = false
    var weekCleared = false
}

struct ChallengeRank: Equatable {
    var title: String
    var index: Int
    /// XP where this rank starts, and where the next one does (nil at the top).
    var floor: Int
    var next: Int?

    static let ranks: [(xp: Int, title: String)] = [
        (0, "Pub Player"), (100, "Regular"), (300, "Club Player"), (600, "County Player"),
        (1000, "Super League"), (1600, "Tour Card Holder"), (2500, "World Champion")
    ]

    static func of(_ xp: Int) -> ChallengeRank {
        var index = 0
        for (i, rank) in ranks.enumerated() where xp >= rank.xp { index = i }
        let next = index + 1 < ranks.count ? ranks[index + 1].xp : nil
        return ChallengeRank(title: ranks[index].title, index: index, floor: ranks[index].xp, next: next)
    }

    /// 0...1 towards the next rank; full at the top.
    func fraction(of xp: Int) -> Double {
        guard let next else { return 1 }
        return min(1, max(0, Double(xp - floor) / Double(next - floor)))
    }
}

enum Challenges {
    /// Extra XP for doing every challenge of a day or a week.
    static let dayBonus = 20
    static let weekBonus = 60

    // MARK: What is asked

    /// Three a day: the daily game, one to do alone and one to do against a friend.
    static func daily(on date: Date, calendar: Calendar = .current) -> [Challenge] {
        let day = DailyChallenge.dayNumber(of: date, calendar: calendar)
        let key = DailyChallenge.key(for: date, calendar: calendar)
        let game = DailyChallenge.on(date, calendar: calendar)

        let featured = Challenge(
            id: "d-\(key)-game", period: .daily, title: "Daily Game", detail: game.rules,
            icon: game.mode.icon, metric: .bestScore, mode: game.mode, featured: true,
            targets: game.tiers, rewards: [15, 15, 20]
        )
        var solo = pick(soloDaily, step: day, salt: 11)
        solo.id = "d-\(key)-solo"
        var versus = pick(versusDaily, step: day, salt: 23)
        versus.id = "d-\(key)-versus"
        return [featured, solo, versus]
    }

    /// Three a week: something big alone, something big against friends, and
    /// something that asks for variety.
    static func weekly(on date: Date, calendar: Calendar = .current) -> [Challenge] {
        let start = weekStart(of: date, calendar: calendar)
        let week = DailyChallenge.dayNumber(of: start, calendar: calendar) / 7
        let key = DailyChallenge.key(for: start, calendar: calendar)

        var picks = [
            pick(soloWeekly, step: week, salt: 3),
            pick(versusWeekly, step: week, salt: 5),
            pick(varietyWeekly, step: week, salt: 7)
        ]
        for i in picks.indices {
            picks[i].id = "w-\(key)-\(i)"
            picks[i].period = .weekly
        }
        return picks
    }

    /// The pool is dealt in a shuffled order, one challenge per day (or week),
    /// so nothing comes back before the whole pool has been through.
    private static func pick(_ pool: [Challenge], step: Int, salt: UInt64) -> Challenge {
        let round = step / pool.count
        var generator = ShuffleGenerator(seed: UInt64(round) &* 7919 &+ salt)
        return pool.shuffled(using: &generator)[step % pool.count]
    }

    private static func quest(
        _ title: String, _ detail: String, _ icon: String, _ metric: ChallengeMetric,
        target: Int, xp: Int, mode: GameMode? = nil, versus: Bool = false
    ) -> Challenge {
        Challenge(title: title, detail: detail, icon: icon, metric: metric, mode: mode, versus: versus,
                  targets: [target], rewards: [xp])
    }

    private static let soloDaily: [Challenge] = [
        quest("Treble Trouble", "Hit 5 trebles", "triangle.fill", .trebles, target: 5, xp: 15),
        quest("Double Up", "Hit 6 doubles", "circle.circle", .doubles, target: 6, xp: 15),
        quest("Bullseye", "Hit the bull 3 times", "scope", .bulls, target: 3, xp: 20),
        quest("Warm-up", "Throw 60 darts", "figure.archery", .darts, target: 60, xp: 10),
        quest("Big Visit", "Score 100 or more in one visit", "bolt.fill", .bestVisit, target: 100, xp: 25),
        quest("Closer", "Finish a 301/501 leg on 40 or more", "checkmark.seal.fill", .bestCheckout, target: 40, xp: 25),
        quest("Count-Up Climb", "Score 180 in one Count-Up game", "chart.line.uptrend.xyaxis", .bestScore,
              target: 180, xp: 20, mode: .countUp),
        quest("Sharp Finisher", "Take out 3 finishes in the Checkout Trainer", "target", .bestScore,
              target: 3, xp: 25, mode: .checkoutTrainer),
        quest("Double Trainer", "Hit 3 doubles in one Doubles Practice", "circle.circle", .bestScore,
              target: 3, xp: 20, mode: .doubles)
    ]

    private static let versusDaily: [Challenge] = [
        quest("Face Off", "Play a game against a friend", "person.2.fill", .matches, target: 1, xp: 15, versus: true),
        quest("Take the Win", "Win a game against a friend", "trophy.fill", .wins, target: 1, xp: 25, versus: true),
        quest("Double Duty", "Play 2 games against friends", "person.2.fill", .matches, target: 2, xp: 25, versus: true),
        quest("Killer Instinct", "Play a game of Killer", "scope", .matches, target: 1, xp: 20,
              mode: .killer, versus: true),
        quest("Cricket Night", "Play a game of Cricket against a friend", "multiply.circle.fill", .matches,
              target: 1, xp: 20, mode: .cricket, versus: true),
        quest("501 Showdown", "Win a 301/501 against a friend", "target", .wins, target: 1, xp: 30,
              mode: .standard, versus: true),
        quest("Barney Time", "Play a Barney Challenge", "crown.fill", .matches, target: 1, xp: 20,
              mode: .barney, versus: true),
        quest("Party Mix", "Play 2 different games with friends", "square.grid.2x2.fill", .modes, target: 2, xp: 30,
              versus: true)
    ]

    private static let soloWeekly: [Challenge] = [
        quest("Century Week", "Throw 300 darts", "figure.archery", .darts, target: 300, xp: 60),
        quest("Treble Hunter", "Hit 25 trebles", "triangle.fill", .trebles, target: 25, xp: 60),
        quest("Double Dip", "Hit 30 doubles", "circle.circle", .doubles, target: 30, xp: 60),
        quest("Bull Run", "Hit the bull 10 times", "scope", .bulls, target: 10, xp: 70),
        quest("Tonner Plus", "Score 140 or more in one visit", "bolt.fill", .bestVisit, target: 140, xp: 80),
        quest("Big Fish", "Finish a 301/501 leg on 80 or more", "checkmark.seal.fill", .bestCheckout, target: 80, xp: 80),
        quest("Daily Habit", "Play the daily game on 4 different days", "calendar", .featuredDays, target: 4, xp: 70)
    ]

    private static let versusWeekly: [Challenge] = [
        quest("Rivalry", "Win 3 games against friends", "trophy.fill", .wins, target: 3, xp: 70, versus: true),
        quest("Club Night", "Play 5 games against friends", "person.3.fill", .matches, target: 5, xp: 60, versus: true),
        quest("501 Champion", "Win 2 games of 301/501 against friends", "target", .wins, target: 2, xp: 80,
              mode: .standard, versus: true),
        quest("Last One Standing", "Win a game of Killer", "scope", .wins, target: 1, xp: 70,
              mode: .killer, versus: true)
    ]

    private static let varietyWeekly: [Challenge] = [
        quest("Jack of All Games", "Play 4 different games", "square.grid.2x2.fill", .modes, target: 4, xp: 60),
        quest("Explorer", "Play 5 different games", "map.fill", .modes, target: 5, xp: 70),
        quest("Marathon", "Play 8 games", "flag.checkered", .matches, target: 8, xp: 60)
    ]

    // MARK: Where a player stands

    static func weekStart(of date: Date, calendar: Calendar = .current) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.start ?? calendar.startOfDay(for: date)
    }

    static func dayEnd(of date: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)) ?? date
    }

    static func weekEnd(of date: Date, calendar: Calendar = .current) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: date)?.end ?? dayEnd(of: date, calendar: calendar)
    }

    /// Everything a player earned so far, and how today and this week look.
    /// Past days and weeks are asked again from their date, so the same
    /// matches always give the same XP.
    static func board(for name: String, records: [MatchRecord], now: Date = Date(), calendar: Calendar = .current) -> ChallengeBoard {
        let key = PlayerName.key(name)
        let all: [ChallengeMatch] = key.isEmpty ? [] : records.compactMap { ChallengeMatch(record: $0, playerKey: key) }
        var board = ChallengeBoard()

        let byDay = Dictionary(grouping: all) { calendar.startOfDay(for: $0.date) }
        for (day, matches) in byDay {
            let results = daily(on: day, calendar: calendar).map { $0.progress(in: matches) }
            board.totalXP += results.reduce(0) { $0 + $1.earned }
            if results.allSatisfy(\.isDone) {
                board.totalXP += dayBonus
                board.clearedDays += 1
            }
        }

        let byWeek = Dictionary(grouping: all) { weekStart(of: $0.date, calendar: calendar) }
        for (start, matches) in byWeek {
            let results = weekly(on: start, calendar: calendar).map { $0.progress(in: matches) }
            board.totalXP += results.reduce(0) { $0 + $1.earned }
            if results.allSatisfy(\.isDone) {
                board.totalXP += weekBonus
                board.clearedWeeks += 1
            }
        }

        board.today = daily(on: now, calendar: calendar)
            .map { $0.progress(in: byDay[calendar.startOfDay(for: now)] ?? []) }
        board.week = weekly(on: now, calendar: calendar)
            .map { $0.progress(in: byWeek[weekStart(of: now, calendar: calendar)] ?? []) }
        board.todayCleared = board.today.allSatisfy(\.isDone)
        board.weekCleared = board.week.allSatisfy(\.isDone)
        return board
    }

    /// What one saved match just added for a player.
    struct Gain: Equatable {
        var player: String
        var titles: [String]
        var xp: Int
    }

    /// For the game over screen: the challenges `newMatch` moved forward, per
    /// player, found by looking at today and this week with and without it.
    static func gains(for names: [String], records: [MatchRecord], newMatch: UUID?, now: Date = Date(), calendar: Calendar = .current) -> [Gain] {
        guard let newMatch, records.contains(where: { $0.id == newMatch }) else { return [] }
        // Only this week matters, which keeps the work small.
        let start = weekStart(of: now, calendar: calendar)
        let recent = records.filter { $0.date >= start }
        let before = recent.filter { $0.id != newMatch }

        var gains: [Gain] = []
        for name in names {
            let after = board(for: name, records: recent, now: now, calendar: calendar)
            let earlier = board(for: name, records: before, now: now, calendar: calendar)
            let xp = after.totalXP - earlier.totalXP
            guard xp > 0 else { continue }

            var titles: [String] = []
            for (new, old) in zip(after.today + after.week, earlier.today + earlier.week) where new.reached > old.reached {
                titles.append(new.challenge.title)
            }
            gains.append(Gain(player: name, titles: titles, xp: xp))
        }
        return gains
    }
}
