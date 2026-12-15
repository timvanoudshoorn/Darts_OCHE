import Foundation

/// State for the checkout trainer: every round a random finish, three darts to
/// take it out on a double. With more players everyone gets the same finish.
struct TrainerState: Codable, Equatable {
    var players: [GamePlayer]
    /// The finish asked in each round.
    var finishes: [Int]

    var currentRound: Int = 0
    var currentPlayerIndex: Int = 0
    var currentTurnDarts: [Dart] = []
    /// What is left of the finish being attempted.
    var remaining: Int
    var successes: [Int]

    var dartLog: [DartLogEntry] = []
    var winnerIndex: Int? = nil
    var isFinished: Bool = false

    init(players: [GamePlayer], finishes: [Int]) {
        let rounds = finishes.isEmpty ? [40] : finishes
        self.players = players
        self.finishes = rounds
        self.remaining = rounds[0]
        self.successes = players.map { _ in 0 }
    }
}

enum TrainerOutcome: Equatable {
    case normal
    case success
    case fail
}

/// The same numbers for the same seed, so a daily challenge is the same for
/// everyone on the day.
struct ShuffleGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

final class TrainerEngine: GameEngineBase<TrainerState> {

    init(players: [GamePlayer], finishes: [Int]) {
        super.init(initialState: TrainerState(players: players, finishes: finishes))
    }

    /// `count` finishes for the chosen level (40, 100 or 170).
    static func finishes(count: Int, maxFinish: Int, seed: UInt64? = nil) -> [Int] {
        let lowest = maxFinish <= 40 ? 2 : (maxFinish <= 100 ? 41 : 61)
        let pool = (lowest...max(lowest, maxFinish)).filter { CheckoutTable.isCheckoutPossible($0) }
        var generator = ShuffleGenerator(seed: seed ?? UInt64.random(in: 0...UInt64.max))
        var picked: [Int] = []
        while picked.count < count {
            picked += pool.shuffled(using: &generator).prefix(count - picked.count)
        }
        return picked
    }

    var players: [GamePlayer] { current.players }
    var finishes: [Int] { current.finishes }
    var currentRound: Int { current.currentRound }
    var currentPlayerIndex: Int { current.currentPlayerIndex }
    var currentPlayer: GamePlayer { current.players[current.currentPlayerIndex] }
    var currentTurnDarts: [Dart] { current.currentTurnDarts }
    var remaining: Int { current.remaining }
    var successes: [Int] { current.successes }
    var winnerIndex: Int? { current.winnerIndex }
    var isGameOver: Bool { current.isFinished }
    var dartLog: [DartLogEntry] { current.dartLog }

    @discardableResult
    func throwDart(_ dart: Dart) -> TrainerOutcome {
        guard !isGameOver else { return .normal }
        var outcome: TrainerOutcome = .normal

        mutate { state in
            let p = state.currentPlayerIndex
            let left = state.remaining - dart.points
            let success = left == 0 && dart.isDouble
            let bust = !success && left < 2
            state.currentTurnDarts.append(dart)
            state.dartLog.append(DartLogEntry(
                playerIndex: p, turnIndex: state.currentRound, dart: dart,
                isBust: bust,
                isCheckoutAttempt: CheckoutTable.isOneDartFinish(state.remaining),
                isCheckoutHit: success,
                target: state.finishes[state.currentRound]
            ))

            if success {
                state.successes[p] += 1
                outcome = .success
            } else if bust || state.currentTurnDarts.count >= 3 {
                outcome = .fail
            } else {
                state.remaining = left
                return
            }

            // Next turn: the next player, or the next finish.
            state.currentTurnDarts = []
            if p < state.players.count - 1 {
                state.currentPlayerIndex = p + 1
            } else if state.currentRound < state.finishes.count - 1 {
                state.currentRound += 1
                state.currentPlayerIndex = 0
            } else {
                state.isFinished = true
                let best = state.successes.max() ?? 0
                let leaders = state.successes.indices.filter { state.successes[$0] == best }
                state.winnerIndex = state.players.count > 1 && best > 0 && leaders.count == 1 ? leaders[0] : nil
            }
            state.remaining = state.finishes[state.currentRound]
        }

        return outcome
    }
}
