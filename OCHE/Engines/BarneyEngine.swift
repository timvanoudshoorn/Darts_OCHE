import Foundation

/// State for the Barney Challenge (named after Raymond van Barneveld): every
/// turn is three darts at one number, 20 down to 15 and then the bull. A
/// single is 1 point, a double 2, a treble 3; the bull is 1 or 2. Most points
/// wins.
struct BarneyState: Codable, Equatable {
    static let targets = [20, 19, 18, 17, 16, 15, 25]

    var players: [GamePlayer]
    var scores: [Int]
    var currentRound: Int = 0
    var currentPlayerIndex: Int = 0
    var currentTurnDarts: [Dart] = []

    var dartLog: [DartLogEntry] = []
    /// Highest total, or nil when the top score is shared (a draw).
    var winnerIndex: Int? = nil
    var isFinished: Bool = false

    /// The number of the round being played (the bull after the last one).
    var target: Int { Self.targets[min(currentRound, Self.targets.count - 1)] }

    init(players: [GamePlayer], handicaps: [Int] = []) {
        self.players = players
        self.scores = players.indices.map { handicaps.headStart($0) }
    }

    /// What `dart` is worth on a turn at `target`.
    static func points(_ dart: Dart, at target: Int) -> Int {
        dart.value == target ? dart.multiplier.rawValue : 0
    }
}

enum BarneyOutcome: Equatable {
    case normal
    case turnComplete(points: Int)
    case gameOver(points: Int)
}

final class BarneyEngine: GameEngineBase<BarneyState> {

    init(players: [GamePlayer], handicaps: [Int] = []) {
        super.init(initialState: BarneyState(players: players, handicaps: handicaps))
    }

    var players: [GamePlayer] { current.players }
    var scores: [Int] { current.scores }
    var currentRound: Int { current.currentRound }
    var target: Int { current.target }
    var currentPlayerIndex: Int { current.currentPlayerIndex }
    var currentPlayer: GamePlayer { current.players[current.currentPlayerIndex] }
    var currentTurnDarts: [Dart] { current.currentTurnDarts }
    var winnerIndex: Int? { current.winnerIndex }
    var isGameOver: Bool { current.isFinished }
    var dartLog: [DartLogEntry] { current.dartLog }

    @discardableResult
    func throwDart(_ dart: Dart) -> BarneyOutcome {
        guard !isGameOver else { return .normal }
        var outcome: BarneyOutcome = .normal

        mutate { state in
            let p = state.currentPlayerIndex
            let target = state.target
            state.currentTurnDarts.append(dart)
            state.dartLog.append(DartLogEntry(playerIndex: p, turnIndex: state.currentRound, dart: dart, target: target))
            state.scores[p] += BarneyState.points(dart, at: target)

            guard state.currentTurnDarts.count >= 3 else { return }

            let earned = state.currentTurnDarts.reduce(0) { $0 + BarneyState.points($1, at: target) }
            outcome = .turnComplete(points: earned)
            state.currentTurnDarts = []

            if p == state.players.count - 1 {
                state.currentRound += 1
                state.currentPlayerIndex = 0
                if state.currentRound >= BarneyState.targets.count {
                    let best = state.scores.max() ?? 0
                    let leaders = state.scores.indices.filter { state.scores[$0] == best }
                    state.winnerIndex = leaders.count == 1 ? leaders[0] : nil
                    state.isFinished = true
                    outcome = .gameOver(points: earned)
                }
            } else {
                state.currentPlayerIndex = p + 1
            }
        }

        return outcome
    }
}
