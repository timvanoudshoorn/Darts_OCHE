import Foundation

/// The parts of a saved match the statistics below are worked out from.
struct MatchSummary {
    var mode: GameMode
    var date: Date
    var playerNames: [String]
    var log: [DartLogEntry]
    var dailyKey: String? = nil

    /// Where `name` sits in this match.
    func seat(of name: String) -> Int? {
        let key = PlayerName.key(name)
        return playerNames.firstIndex { PlayerName.key($0) == key }
    }
}

extension MatchRecord {
    var summary: MatchSummary {
        MatchSummary(mode: mode, date: date, playerNames: playerNames, log: dartLog, dailyKey: dailyKey)
    }
}

/// A kind of finish whose dart counts can be compared with each other.
enum FinishVariant: Hashable {
    case x01(Int)
    case drill170

    static let all: [FinishVariant] = [.x01(170), .x01(201), .x01(301), .x01(501), .x01(701), .drill170]

    var title: String {
        switch self {
        case .x01(let score): return "\(score)"
        case .drill170: return "170 drill"
        }
    }
}

enum FinishStats {
    /// Fewest darts `name` needed to finish each variant.
    static func best(for name: String, in matches: [MatchSummary]) -> [FinishVariant: Int] {
        var result: [FinishVariant: Int] = [:]
        func keep(_ variant: FinishVariant, _ darts: Int) {
            result[variant] = min(result[variant] ?? darts, darts)
        }
        for match in matches {
            guard let seat = match.seat(of: name) else { continue }
            if match.mode == .standard {
                for leg in wonLegs(match.log, player: seat) where FinishVariant.all.contains(.x01(leg.score)) {
                    keep(.x01(leg.score), leg.darts)
                }
            } else if match.mode == .practice170, let darts = drillDarts(match.log) {
                keep(.drill170, darts)
            }
        }
        return result
    }

    /// Fewest darts the players needed together in the 170 drill. Older
    /// matches hold several finishes, each counted on its own.
    static func drillDarts(_ log: [DartLogEntry]) -> Int? {
        var best: Int? = nil
        var count = 0
        for entry in log {
            count += 1
            if entry.isCheckoutHit {
                best = min(best ?? count, count)
                count = 0
            }
        }
        return best
    }

    /// The legs `player` won: what they scored (the starting score) and with
    /// how many darts.
    static func wonLegs(_ log: [DartLogEntry], player: Int) -> [(score: Int, darts: Int)] {
        let own = log.filter { $0.playerIndex == player }
        let legs = Dictionary(grouping: own) { $0.leg ?? 0 }
        var won: [(score: Int, darts: Int)] = []
        for entries in legs.values where entries.contains(where: { $0.isCheckoutHit && $0.winningSeats == nil }) {
            var score = 0
            for turn in entries.groupedByTurn(playerIndex: player) where !turn.darts.contains(where: { $0.isBust }) {
                score += turn.darts.reduce(0) { $0 + $1.dart.points }
            }
            won.append((score: score, darts: entries.count))
        }
        return won
    }
}

struct DoubleRecord: Equatable, Identifiable {
    var target: Int
    var hits: Int
    var attempts: Int
    var id: Int { target }
    var rate: Double { attempts > 0 ? Double(hits) / Double(attempts) : 0 }
}

enum DoubleStats {
    /// Every double `name` practised, weakest first.
    static func records(for name: String, in matches: [MatchSummary]) -> [DoubleRecord] {
        var byTarget: [Int: DoubleRecord] = [:]
        for match in matches where match.mode == .doubles {
            guard let seat = match.seat(of: name) else { continue }
            for entry in match.log where entry.playerIndex == seat {
                guard let target = entry.target else { continue }
                var record = byTarget[target] ?? DoubleRecord(target: target, hits: 0, attempts: 0)
                record.attempts += 1
                if entry.isCheckoutHit { record.hits += 1 }
                byTarget[target] = record
            }
        }
        // At the same rate, the one missed more often is the weaker.
        return byTarget.values.sorted {
            if $0.rate != $1.rate { return $0.rate < $1.rate }
            if $0.attempts != $1.attempts { return $0.attempts > $1.attempts }
            return $0.target < $1.target
        }
    }
}

struct BarneyRecord: Equatable {
    var games = 0
    var bestTotal = 0
    /// Most points in one turn per number.
    var bestPerNumber: [Int: Int] = [:]

    /// The number with the best turn.
    var bestNumber: (target: Int, points: Int)? {
        var best: (target: Int, points: Int)? = nil
        for target in BarneyState.targets {
            if let points = bestPerNumber[target], points > (best?.points ?? -1) {
                best = (target: target, points: points)
            }
        }
        return best
    }

    static func of(_ name: String, in matches: [MatchSummary]) -> BarneyRecord {
        var record = BarneyRecord()
        for match in matches where match.mode == .barney {
            guard let seat = match.seat(of: name) else { continue }
            record.games += 1
            var turns: [Int: Int] = [:]
            for entry in match.log where entry.playerIndex == seat {
                guard let target = entry.target else { continue }
                turns[target, default: 0] += BarneyState.points(entry.dart, at: target)
            }
            record.bestTotal = max(record.bestTotal, turns.values.reduce(0, +))
            for (target, points) in turns {
                record.bestPerNumber[target] = max(record.bestPerNumber[target] ?? 0, points)
            }
        }
        return record
    }
}

struct WeekRecord: Identifiable, Equatable {
    /// First day of the week.
    var start: Date
    var matches: Int
    /// 3-dart average over the week's standard-darts matches, if any.
    var average: Double?
    var bestCheckout: Int
    var id: Date { start }

    /// The last `limit` weeks in which `name` played, newest first.
    static func weeks(for name: String, in matches: [MatchSummary], limit: Int = 6, calendar: Calendar = .current) -> [WeekRecord] {
        let played = matches.filter { $0.seat(of: name) != nil }
        let byWeek = Dictionary(grouping: played) {
            calendar.dateInterval(of: .weekOfYear, for: $0.date)?.start ?? $0.date
        }
        return byWeek.keys.sorted(by: >).prefix(limit).map { start in
            let week = byWeek[start] ?? []
            var darts = 0, points = 0, checkout = 0
            for match in week where match.mode == .standard {
                guard let seat = match.seat(of: name) else { continue }
                let stats = MatchStatistics.compute(from: match.log, playerIndex: seat)
                darts += stats.dartsThrown
                points += stats.totalScoredPoints
                checkout = max(checkout, stats.highestCheckout)
            }
            return WeekRecord(
                start: start, matches: week.count,
                average: darts > 0 ? Double(points) / Double(darts) * 3 : nil,
                bestCheckout: checkout
            )
        }
    }
}
