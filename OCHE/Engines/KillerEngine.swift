import Foundation

/// State for Killer.
///
/// Rules implemented:
/// - **Assignment ("bull-off")**: each player throws one dart in turn. Landing on
///   an unclaimed number 1-20 assigns that as their number. Misses, Bull, or an
///   already-claimed number don't count — that player throws again.
/// - **Lives**: everyone starts with none. Hitting your own number adds lives
///   equal to the multiplier, up to the match's maximum.
/// - **Killer**: a player with the maximum number of lives.
/// - **Killing**: a Killer who hits another player's number takes lives equal
///   to the multiplier (single 1, double 2, triple 3). The victim is no longer
///   a Killer until back at the maximum.
/// - **Self-damage**: a Killer who hits their own number loses lives the same way.
/// - **Out**: being hit down to 0, or being hit while still on 0.
/// - **Win**: last player still in wins.
struct KillerState: Codable, Equatable {
    enum Phase: Codable, Equatable {
        case assignment
        case playing
    }

    var players: [GamePlayer]
    var startingLives: Int

    /// Each player's assigned board number (1-20), or `nil` until assigned.
    var assignedNumber: [Int?]
    /// 0...startingLives; at the maximum the player is a Killer.
    var lives: [Int]
    var isOut: [Bool]

    var phase: Phase = .assignment
    /// Whose turn it is during the assignment ("bull-off") phase.
    var assignmentPlayerIndex: Int = 0

    var currentPlayerIndex: Int = 0
    var currentTurnDarts: [Dart] = []
    var turnsCompleted: [Int]

    var dartLog: [DartLogEntry] = []
    var winnerIndex: Int? = nil

    var isGameOver: Bool { winnerIndex != nil }

    init(players: [GamePlayer], startingLives: Int = 3, handicaps: [Int] = []) {
        self.players = players
        self.startingLives = startingLives
        self.assignedNumber = players.map { _ in nil }
        // A head start is lives already collected, short of being a Killer.
        self.lives = players.indices.map { min(max(0, handicaps.headStart($0)), startingLives - 1) }
        self.isOut = players.map { _ in false }
        self.turnsCompleted = players.map { _ in 0 }
    }
}

final class KillerEngine: GameEngineBase<KillerState> {

    init(players: [GamePlayer], startingLives: Int = 3, handicaps: [Int] = []) {
        super.init(initialState: KillerState(players: players, startingLives: startingLives, handicaps: handicaps))
    }

    var players: [GamePlayer] { current.players }
    var phase: KillerState.Phase { current.phase }
    var currentPlayerIndex: Int { current.phase == .assignment ? current.assignmentPlayerIndex : current.currentPlayerIndex }
    var currentPlayer: GamePlayer { current.players[currentPlayerIndex] }
    var currentTurnDarts: [Dart] { current.currentTurnDarts }
    var winnerIndex: Int? { current.winnerIndex }
    var isGameOver: Bool { current.isGameOver }
    var dartLog: [DartLogEntry] { current.dartLog }

    func assignedNumber(for player: Int) -> Int? { current.assignedNumber[player] }
    /// Lives needed to be a Killer.
    var maxLives: Int { current.startingLives }
    func isLive(_ player: Int) -> Bool { !current.isOut[player] && current.lives[player] >= current.startingLives }
    func isOut(_ player: Int) -> Bool { current.isOut[player] }
    func lives(for player: Int) -> Int { current.lives[player] }

    /// Throws one dart during the bull-off assignment phase. If `dart` lands on
    /// an unclaimed number 1-20, that player is assigned the number and the
    /// bull-off moves to the next player; otherwise nothing changes (rethrow).
    @discardableResult
    func throwAssignmentDart(_ dart: Dart) -> Bool {
        guard current.phase == .assignment else { return false }
        var assigned = false

        mutate { state in
            let p = state.assignmentPlayerIndex
            if dart.value >= 1, dart.value <= 20, !state.assignedNumber.contains(dart.value) {
                state.assignedNumber[p] = dart.value
                assigned = true
                if p == state.players.count - 1 {
                    state.phase = .playing
                } else {
                    state.assignmentPlayerIndex = p + 1
                }
            }
        }

        return assigned
    }

    /// Throws one dart during normal play.
    @discardableResult
    func throwDart(_ dart: Dart) -> Bool {
        guard current.phase == .playing, !isGameOver else { return false }
        var gameEnded = false

        mutate { state in
            let p = state.currentPlayerIndex
            state.currentTurnDarts.append(dart)

            if dart.value >= 1, dart.value <= 20, dart.points > 0,
               let target = state.assignedNumber.firstIndex(of: dart.value), !state.isOut[target] {
                let hits = dart.multiplier.rawValue
                let isKiller = state.lives[p] >= state.startingLives

                if target == p, !isKiller {
                    state.lives[p] = min(state.startingLives, state.lives[p] + hits)
                } else if isKiller {
                    state.lives[target] = max(0, state.lives[target] - hits)
                    if state.lives[target] == 0 { state.isOut[target] = true }
                }
            }

            state.dartLog.append(DartLogEntry(playerIndex: p, turnIndex: state.turnsCompleted[p], dart: dart))

            let alive = state.players.indices.filter { !state.isOut[$0] }
            if alive.count <= 1 {
                state.winnerIndex = alive.first ?? p
                gameEnded = true
            } else if state.currentTurnDarts.count >= 3 || state.isOut[p] {
                // A player who knocked themselves out cannot keep throwing.
                state.turnsCompleted[p] += 1
                state.currentTurnDarts = []
                var next = (p + 1) % state.players.count
                while state.isOut[next], next != p {
                    next = (next + 1) % state.players.count
                }
                state.currentPlayerIndex = next
            }
        }

        return gameEnded
    }
}
