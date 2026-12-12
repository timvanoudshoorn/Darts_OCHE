import Foundation

/// A light-hearted title for something that stood out in one match.
struct MatchAward: Equatable, Identifiable {
    var title: String
    var playerIndex: Int
    var detail: String
    var icon: String

    var id: String { title }

    /// The most notable awards of a match, at most `limit`. None for a solo
    /// game: there is nobody to stand out from.
    static func awards(for dartLog: [DartLogEntry], playerCount: Int, limit: Int = 3) -> [MatchAward] {
        guard playerCount > 1 else { return [] }
        let players = 0..<playerCount
        let darts = players.map { p in dartLog.filter { $0.playerIndex == p } }
        let turns = players.map { dartLog.groupedByTurn(playerIndex: $0) }

        func points(_ turn: [DartLogEntry]) -> Int {
            turn.contains { $0.isBust } ? 0 : turn.reduce(0) { $0 + $1.dart.points }
        }

        var found: [MatchAward] = []

        /// Gives the award to whoever has the most, if that is at least
        /// `minimum` and nobody else has as many.
        func most(_ title: String, _ icon: String, minimum: Int, count: (Int) -> Int, detail: (Int) -> String) {
            let counts = players.map(count)
            guard let best = counts.max(), best >= minimum,
                  counts.filter({ $0 == best }).count == 1,
                  let winner = counts.firstIndex(of: best) else { return }
            found.append(MatchAward(title: title, playerIndex: winner, detail: detail(best), icon: icon))
        }

        most("Maximum", "star.fill", minimum: 1,
             count: { p in turns[p].filter { points($0.darts) == 180 }.count },
             detail: { "\($0) x 180" })
        most("Big Hitter", "bolt.fill", minimum: 100,
             count: { p in turns[p].map { points($0.darts) }.max() ?? 0 },
             detail: { "\($0) in one visit" })
        most("Bust King", "crown.fill", minimum: 2,
             count: { p in darts[p].filter(\.isBust).count },
             detail: { "\($0) busts" })
        most("Double Trouble", "arrow.triangle.2.circlepath", minimum: 4,
             count: { p in darts[p].filter { $0.isCheckoutAttempt && !$0.isCheckoutHit }.count },
             detail: { "\($0) missed finishes" })
        most("Wall Painter", "paintbrush.fill", minimum: 3,
             count: { p in darts[p].filter { $0.dart.isMiss }.count },
             detail: { "\($0) darts off the board" })
        most("Sharpshooter", "scope", minimum: 3,
             count: { p in darts[p].filter { $0.dart.multiplier == .triple && !$0.dart.isMiss }.count },
             detail: { "\($0) trebles" })
        most("Breakfast Club", "cup.and.saucer.fill", minimum: 1,
             count: { p in turns[p].filter { $0.darts.count == 3 && points($0.darts) == 26 }.count },
             detail: { "scored 26, \($0)x" })

        return Array(found.prefix(limit))
    }
}
