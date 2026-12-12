import Foundation

/// The score between two players over every match they played against each
/// other, one on one.
struct Rivalry: Equatable {
    struct Result {
        var date: Date
        var players: [String]
        var winner: String?
    }

    var winsA = 0
    var winsB = 0
    /// Who won the most recent matches in a row, and how many.
    var streakHolder: String? = nil
    var streak = 0
    /// Winners of the latest matches, newest first (at most 8).
    var recent: [String] = []

    var played: Int { winsA + winsB }

    static func between(_ a: String, _ b: String, results: [Result]) -> Rivalry {
        let (keyA, keyB) = (PlayerName.key(a), PlayerName.key(b))
        var rivalry = Rivalry()
        var streakRunning = true

        for result in results.sorted(by: { $0.date > $1.date }) {
            // Only duels: in a match with more people nobody "beat" anyone.
            guard result.players.count == 2,
                  Set(result.players.map(PlayerName.key)) == [keyA, keyB],
                  let winner = result.winner else { continue }
            let name: String
            if PlayerName.key(winner) == keyA {
                rivalry.winsA += 1
                name = a
            } else {
                rivalry.winsB += 1
                name = b
            }
            if rivalry.recent.count < 8 { rivalry.recent.append(name) }
            if streakRunning {
                if rivalry.streakHolder == nil || rivalry.streakHolder == name {
                    rivalry.streakHolder = name
                    rivalry.streak += 1
                } else {
                    streakRunning = false
                }
            }
        }
        return rivalry
    }
}

extension MatchRecord {
    var rivalryResult: Rivalry.Result {
        Rivalry.Result(
            date: date,
            players: playerNames,
            winner: winnerIndex.flatMap { playerNames.indices.contains($0) ? playerNames[$0] : nil }
        )
    }
}
