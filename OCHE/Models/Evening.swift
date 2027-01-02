import Foundation
import SwiftData

/// One player's line in the evening ranking.
struct EveningStanding: Codable, Equatable, Identifiable {
    var name: String
    var legs: Int = 0
    var points: Int = 0
    var darts: Int = 0
    var highestCheckout: Int = 0
    /// Legs finished in the matches this player was in, won or lost.
    var legsPlayed: Int = 0
    var firstNinePoints: Int = 0
    var firstNineDarts: Int = 0
    var checkoutAttempts: Int = 0
    var checkoutHits: Int = 0
    var highestTurn: Int = 0
    var bestLegDarts: Int? = nil
    var oneHundredPlus: Int = 0
    var oneFortyPlus: Int = 0
    var oneEightys: Int = 0

    var firstNineAverage: Double { firstNineDarts > 0 ? Double(firstNinePoints) / Double(firstNineDarts) * 3 : 0 }
    var checkoutPercentage: Double? {
        checkoutAttempts > 0 ? Double(checkoutHits) / Double(checkoutAttempts) * 100 : nil
    }
    var legsLost: Int { legsPlayed - legs }

    var id: String { PlayerName.key(name) }
    var average: Double { darts > 0 ? Double(points) / Double(darts) * 3 : 0 }
}

/// A running evening session. Only its start is stored: the ranking is read
/// from the same match history the player stats come from, so nothing is
/// counted twice and no stored data changes shape.
struct Evening: Codable, Equatable {
    var start: Date

    private static let key = "evening.current"

    static func load() -> Evening? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Evening.self, from: $0) }
    }

    static func start(at date: Date = Date()) {
        if let data = try? JSONEncoder().encode(Evening(start: date)) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }

    /// The 301/501 matches of this evening, plus the legs already finished in
    /// the match that is still open.
    func standings(records: [MatchRecord], unfinished: SavedMatch?) -> [EveningStanding] {
        Self.ranking(games(records: records, unfinished: unfinished))
    }

    func games(records: [MatchRecord], unfinished: SavedMatch?) -> [(names: [String], log: [DartLogEntry])] {
        var games: [(names: [String], log: [DartLogEntry])] = records
            .filter { $0.mode == .standard && $0.date >= start }
            .map { ($0.playerNames, $0.dartLog) }
        if let unfinished, let at = unfinished.eveningAt, at >= start,
           let state = Self.finishedLegState(unfinished) {
            games.append((state.players.map(\.name), state.dartLog))
        }
        return games
    }

    /// Whether a seat counts: the computer and unnamed guests do not, as in
    /// the player stats.
    static func isRanked(_ name: String) -> Bool {
        !PlayerName.isPlaceholder(name) && PlayerName.key(name) != PlayerName.key(DartBot.name)
    }

    /// Most legs first; a tie goes to the higher average.
    static func ranking(_ games: [(names: [String], log: [DartLogEntry])]) -> [EveningStanding] {
        var table: [String: EveningStanding] = [:]
        for game in games {
            for (i, name) in game.names.enumerated() {
                guard isRanked(name) else { continue }
                let stats = MatchStatistics.compute(from: game.log, playerIndex: i)
                // A team leg counts for both, also for a partner who never threw.
                let won = game.log.filter { $0.isCheckoutHit && ($0.winningSeats?.contains(i) ?? ($0.playerIndex == i)) }.count
                guard stats.dartsThrown > 0 || won > 0 else { continue }
                var line = table[PlayerName.key(name)] ?? EveningStanding(name: PlayerName.clean(name))
                // A leg thrown alone is practice, not a win.
                if game.names.count > 1 {
                    line.legs += won
                    line.legsPlayed += game.log.filter(\.isCheckoutHit).count
                }
                line.points += stats.totalScoredPoints
                line.darts += stats.dartsThrown
                line.highestCheckout = max(line.highestCheckout, stats.highestCheckout)
                line.firstNinePoints += stats.firstNinePoints
                line.firstNineDarts += stats.firstNineDarts
                line.checkoutAttempts += stats.checkoutAttempts
                line.checkoutHits += stats.checkoutHits
                line.highestTurn = max(line.highestTurn, stats.highestTurn)
                if let leg = stats.bestLegDarts {
                    line.bestLegDarts = min(line.bestLegDarts ?? leg, leg)
                }
                line.oneHundredPlus += stats.oneHundredPlus
                line.oneFortyPlus += stats.oneFortyPlus
                line.oneEightys += stats.oneEightys
                table[line.id] = line
            }
        }
        return table.values.sorted {
            if $0.legs != $1.legs { return $0.legs > $1.legs }
            if $0.average != $1.average { return $0.average > $1.average }
            return $0.id < $1.id
        }
    }

    /// The open match's state, if it is 301/501 with at least one finished leg.
    private static func finishedLegState(_ saved: SavedMatch) -> X01State? {
        guard saved.mode == .standard,
              let state = try? JSONDecoder().decode(X01State.self, from: saved.state),
              state.dartLog.contains(where: { $0.isCheckoutHit }) else { return nil }
        return state
    }

    /// Call before an unfinished match is thrown away. If legs were finished in
    /// it during an evening, it is stored in the history and player stats, as a
    /// match nobody won.
    static func keepLegs(of saved: SavedMatch, in context: ModelContext) {
        guard let at = saved.eveningAt, let state = finishedLegState(saved) else { return }
        let stats = state.players.indices.map { MatchStatistics.compute(from: state.dartLog, playerIndex: $0) }
        let record = MatchRecord(mode: .standard, playerNames: state.players.map(\.name), winnerIndex: nil, stats: stats, dartLog: state.dartLog)
        record.date = at
        context.insert(record)

        let existing = (try? context.fetch(FetchDescriptor<PlayerProfile>())) ?? []
        for (i, player) in state.players.enumerated() {
            guard !PlayerName.isPlaceholder(player.name), player.botLevel == nil else { continue }
            let key = PlayerName.key(player.name)
            let profile = existing.first { PlayerName.key($0.name) == key } ?? {
                let new = PlayerProfile(name: PlayerName.clean(player.name))
                context.insert(new)
                return new
            }()
            profile.record(stats: stats[i], won: false)
        }
        try? context.save()
    }
}
