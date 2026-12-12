import Foundation

/// A knockout tournament of 301/501 matches for 3 to 8 players.
struct Tournament: Codable, Equatable {
    struct Match: Codable, Equatable {
        var a: String? = nil
        var b: String? = nil
        var winner: String? = nil

        var isReady: Bool { a != nil && b != nil && winner == nil }
    }

    static let playerRange = 3...8

    /// Round by round; the last round is the final.
    var rounds: [[Match]]
    var startingScore: Int
    var legs: Int

    /// `players` in draw order. When their number is not 4 or 8, the first
    /// ones drawn skip the first round.
    init(players: [String], startingScore: Int, legs: Int) {
        self.startingScore = startingScore
        self.legs = legs

        let size = players.count <= 4 ? 4 : 8
        var byes = size - players.count
        var waiting = players[...]
        var first: [Match] = []
        for _ in 0..<(size / 2) {
            var match = Match(a: waiting.popFirst())
            if byes > 0 {
                byes -= 1
            } else {
                match.b = waiting.popFirst()
            }
            first.append(match)
        }
        var rounds = [first]
        var count = size / 4
        while count >= 1 {
            rounds.append(Array(repeating: Match(), count: count))
            count /= 2
        }
        self.rounds = rounds

        for index in first.indices where first[index].b == nil {
            if let player = first[index].a { advance(round: 0, index: index, winner: player) }
        }
    }

    var champion: String? { rounds.last?.first?.winner }

    /// The next match to play, as `round * 100 + index`.
    var nextMatchID: Int? {
        for (r, matches) in rounds.enumerated() {
            if let i = matches.firstIndex(where: \.isReady) { return r * 100 + i }
        }
        return nil
    }

    func match(_ id: Int) -> Match? {
        let (r, i) = (id / 100, id % 100)
        guard rounds.indices.contains(r), rounds[r].indices.contains(i) else { return nil }
        return rounds[r][i]
    }

    /// Records who won a match. Ignored if that match is not waiting for a
    /// result or the name did not play in it.
    mutating func report(_ id: Int, winner: String) {
        guard let match = match(id), match.isReady, winner == match.a || winner == match.b else { return }
        advance(round: id / 100, index: id % 100, winner: winner)
    }

    private mutating func advance(round: Int, index: Int, winner: String) {
        rounds[round][index].winner = winner
        guard round + 1 < rounds.count else { return }
        if index % 2 == 0 {
            rounds[round + 1][index / 2].a = winner
        } else {
            rounds[round + 1][index / 2].b = winner
        }
    }

    func roundName(_ round: Int) -> String {
        switch rounds.count - round {
        case 1: return "Final"
        case 2: return "Semi-finals"
        default: return "Quarter-finals"
        }
    }

    // MARK: Saved between launches

    private static let key = "tournament.current"

    static func load() -> Tournament? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(Tournament.self, from: $0) }
    }

    static func save(_ tournament: Tournament?) {
        if let tournament, let data = try? JSONEncoder().encode(tournament) {
            UserDefaults.standard.set(data, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
