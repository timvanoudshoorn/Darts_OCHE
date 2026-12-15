import Foundation

/// State for doubles practice: aim at one double, say for every dart whether
/// it went in. The target can be changed at any time.
struct DoublesState: Codable, Equatable {
    var players: [GamePlayer]
    /// 1-20, or 25 for the bull.
    var target: Int
    /// Turns each player gets; nil goes on until the player stops.
    var turnLimit: Int?

    var currentPlayerIndex: Int = 0
    var currentTurnDarts: [Dart] = []
    var turnsCompleted: [Int]
    var attempts: [Int]
    var hits: [Int]

    var dartLog: [DartLogEntry] = []
    var winnerIndex: Int? = nil
    var isSessionOver: Bool = false

    init(players: [GamePlayer], target: Int, turnLimit: Int? = nil) {
        self.players = players
        self.target = target
        self.turnLimit = turnLimit
        self.turnsCompleted = players.map { _ in 0 }
        self.attempts = players.map { _ in 0 }
        self.hits = players.map { _ in 0 }
    }
}

final class DoublesEngine: GameEngineBase<DoublesState> {

    init(players: [GamePlayer], target: Int, turnLimit: Int? = nil) {
        super.init(initialState: DoublesState(players: players, target: target, turnLimit: turnLimit))
    }

    var players: [GamePlayer] { current.players }
    var target: Int { current.target }
    var turnLimit: Int? { current.turnLimit }
    var currentPlayerIndex: Int { current.currentPlayerIndex }
    var currentPlayer: GamePlayer { current.players[current.currentPlayerIndex] }
    var currentTurnDarts: [Dart] { current.currentTurnDarts }
    var turnsCompleted: [Int] { current.turnsCompleted }
    var attempts: [Int] { current.attempts }
    var hits: [Int] { current.hits }
    var winnerIndex: Int? { current.winnerIndex }
    var isSessionOver: Bool { current.isSessionOver }
    var dartLog: [DartLogEntry] { current.dartLog }

    static func label(_ target: Int) -> String { target == 25 ? "BULL" : "D\(target)" }

    func setTarget(_ target: Int) {
        guard target != current.target, !isSessionOver else { return }
        mutate { $0.target = target }
    }

    func throwDart(hit: Bool) {
        guard !isSessionOver else { return }
        mutate { state in
            let p = state.currentPlayerIndex
            let dart = hit ? Dart(value: state.target, multiplier: .double) : Dart.miss
            state.currentTurnDarts.append(dart)
            state.dartLog.append(DartLogEntry(
                playerIndex: p, turnIndex: state.turnsCompleted[p], dart: dart,
                isCheckoutAttempt: true, isCheckoutHit: hit, target: state.target
            ))
            state.attempts[p] += 1
            if hit { state.hits[p] += 1 }

            guard state.currentTurnDarts.count >= 3 else { return }
            state.turnsCompleted[p] += 1
            state.currentTurnDarts = []
            state.currentPlayerIndex = (p + 1) % state.players.count
            if let limit = state.turnLimit, state.turnsCompleted.allSatisfy({ $0 >= limit }) {
                Self.finish(&state)
            }
        }
    }

    func endSession() {
        guard !isSessionOver else { return }
        mutate { Self.finish(&$0) }
    }

    /// Ends the session; with more players the best hit rate wins.
    private static func finish(_ state: inout DoublesState) {
        state.isSessionOver = true
        guard state.players.count > 1 else { return }
        let rates = state.players.indices.map {
            state.attempts[$0] > 0 ? Double(state.hits[$0]) / Double(state.attempts[$0]) : 0
        }
        let best = rates.max() ?? 0
        let leaders = rates.indices.filter { rates[$0] == best }
        state.winnerIndex = best > 0 && leaders.count == 1 ? leaders[0] : nil
    }
}
