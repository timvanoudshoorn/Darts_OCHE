import Foundation

/// State for Standard Darts (301 / 501), double-out.
struct X01State: Codable, Equatable {
    var players: [GamePlayer]
    var startingScore: Int

    /// Remaining score per player.
    var scores: [Int]
    /// Score this player had at the start of the *current* turn — used to
    /// revert a bust to exactly where the turn began.
    var scoreAtTurnStart: Int

    var currentPlayerIndex: Int = 0
    var currentTurnDarts: [Dart] = []

    /// Number of *completed* turns per player, used to tag `DartLogEntry.turnIndex`
    /// for stats like the first-9 average.
    var turnsCompleted: [Int]

    var dartLog: [DartLogEntry] = []
    var winnerIndex: Int? = nil

    /// First to this many legs wins a set; first to `setsToWin` sets wins
    /// the match. Both 1 means one leg decides it.
    var legsToWin: Int
    var setsToWin: Int
    /// The leg being played, counting from 0 over the whole match.
    var leg: Int = 0
    /// Legs won in the current set, per player.
    var legsWon: [Int]
    var setsWon: [Int]

    var isGameOver: Bool { winnerIndex != nil }

    /// Points each player starts ahead (negative: behind). Optional so matches
    /// saved by older builds still decode.
    var handicaps: [Int]? = nil

    /// What player `index` has to score in a leg.
    func startScore(_ index: Int) -> Int {
        max(2, startingScore - (handicaps ?? []).headStart(index))
    }

    /// The seats sharing a score with `index`, itself included.
    func mates(of index: Int) -> [Int] {
        guard let team = players[index].team else { return [index] }
        return players.indices.filter { players[$0].team == team }
    }

    mutating func setScore(_ score: Int, of index: Int) {
        for seat in mates(of: index) { scores[seat] = score }
    }

    init(players: [GamePlayer], startingScore: Int, legsToWin: Int = 1, setsToWin: Int = 1, handicaps: [Int] = []) {
        self.players = players
        self.startingScore = startingScore
        self.legsToWin = max(1, legsToWin)
        self.setsToWin = max(1, setsToWin)
        self.legsWon = players.map { _ in 0 }
        self.setsWon = players.map { _ in 0 }
        self.handicaps = handicaps.contains { $0 != 0 } ? handicaps : nil
        self.scores = players.indices.map { max(2, startingScore - handicaps.headStart($0)) }
        self.scoreAtTurnStart = max(2, startingScore - handicaps.headStart(0))
        self.turnsCompleted = players.map { _ in 0 }
    }
}

/// Result of a single dart throw, used by the UI to drive popups/animations.
enum X01ThrowOutcome: Equatable {
    case normal
    case bust
    /// The match is won.
    case checkout
    /// A leg is won, the match goes on with the next one.
    case legWon
    case turnComplete
}

final class X01Engine: GameEngineBase<X01State> {

    init(players: [GamePlayer], startingScore: Int, legsToWin: Int = 1, setsToWin: Int = 1, handicaps: [Int] = []) {
        super.init(initialState: X01State(players: players, startingScore: startingScore, legsToWin: legsToWin, setsToWin: setsToWin, handicaps: handicaps))
    }

    var players: [GamePlayer] { current.players }
    var scores: [Int] { current.scores }
    var currentPlayerIndex: Int { current.currentPlayerIndex }
    var currentTurnDarts: [Dart] { current.currentTurnDarts }
    var winnerIndex: Int? { current.winnerIndex }
    var isGameOver: Bool { current.isGameOver }
    var dartLog: [DartLogEntry] { current.dartLog }
    var leg: Int { current.leg }
    var legsWon: [Int] { current.legsWon }
    var setsWon: [Int] { current.setsWon }
    /// Whether it takes more than one leg to win.
    var hasLegs: Bool { current.legsToWin > 1 || current.setsToWin > 1 }

    var currentPlayer: GamePlayer { current.players[current.currentPlayerIndex] }

    /// While a typed-in visit is replayed dart by dart, this overrides which
    /// darts count as checkout attempts (nil = work it out per dart).
    private var attemptOverride: [Bool]? = nil

    func remaining(for playerIndex: Int) -> Int { current.scores[playerIndex] }

    /// Checkout suggestions for the active player's current remaining score —
    /// a few alternative same-dart-count routes when more than one exists.
    var checkoutSuggestions: [CheckoutTable.Suggestion] {
        CheckoutTable.suggestions(for: current.scores[current.currentPlayerIndex])
    }

    /// Throws a dart for the current player. Returns the outcome so the UI can
    /// trigger the right popup/animation.
    @discardableResult
    func throwDart(_ dart: Dart) -> X01ThrowOutcome {
        guard !isGameOver else { return .normal }

        var outcome: X01ThrowOutcome = .normal

        mutate { state in
            let playerIndex = state.currentPlayerIndex
            let remainingBefore = state.scores[playerIndex]
            let newRemaining = remainingBefore - dart.points

            let isBust = newRemaining < 0
                || newRemaining == 1
                || (newRemaining == 0 && !dart.isDouble)

            var entry = DartLogEntry(
                playerIndex: playerIndex,
                turnIndex: state.turnsCompleted[playerIndex],
                dart: dart,
                isBust: isBust,
                isCheckoutAttempt: attemptOverride?[min(state.currentTurnDarts.count, 2)] ?? CheckoutTable.isOneDartFinish(remainingBefore),
                isCheckoutHit: !isBust && newRemaining == 0,
                leg: state.leg
            )
            if entry.isCheckoutHit, state.players[playerIndex].team != nil {
                entry.winningSeats = state.mates(of: playerIndex)
            }

            state.currentTurnDarts.append(dart)
            state.dartLog.append(entry)

            if isBust {
                outcome = .bust
                state.setScore(state.scoreAtTurnStart, of: playerIndex)
                endTurn(&state)
            } else if newRemaining == 0 {
                state.setScore(0, of: playerIndex)
                state.turnsCompleted[playerIndex] += 1
                outcome = finishLeg(&state, winner: playerIndex)
            } else {
                state.setScore(newRemaining, of: playerIndex)
                if state.currentTurnDarts.count >= 3 {
                    outcome = .turnComplete
                    endTurn(&state)
                }
            }
        }

        return outcome
    }

    /// What typing a visit total would do to the current player, so the UI
    /// knows which follow-up question (if any) to ask.
    enum VisitKind: Equatable {
        case invalid
        case finish          // total == remaining: ask how many darts it took
        case bust            // overshoot, or leaves 1
        case normal(askDoubles: Bool)
    }

    func visitKind(total: Int) -> VisitKind {
        let remaining = current.scores[current.currentPlayerIndex]
        guard VisitDecomposer.isPossible(total: total) else { return .invalid }
        if total == remaining {
            // Misses can stand in for unused darts, so three darts covers 1-3.
            // A total that reaches zero but cannot end on a double (159, say)
            // is a bust, not a typo.
            return VisitDecomposer.darts(total: total, count: 3, lastMustBeDouble: true) == nil ? .bust : .finish
        }
        if total > remaining || remaining - total == 1 { return .bust }
        return .normal(askDoubles: Self.couldHaveThrownAtDouble(remaining: remaining, scored: total))
    }

    /// Whether a visit that did not finish can have had darts at a double, so
    /// it is worth asking. Either the player started on a one-dart finish, or
    /// one scoring dart could have brought them there (110 and lower) and they
    /// ended the visit in double range (50 or lower).
    static func couldHaveThrownAtDouble(remaining: Int, scored: Int) -> Bool {
        if CheckoutTable.isOneDartFinish(remaining) { return true }
        return remaining <= 110 && remaining - scored <= 50
    }

    /// Plays a typed-in visit total as darts. `dartsUsed` only matters for a
    /// finish; `doubleDarts` is how many darts were thrown at a double when the
    /// visit started in checkout range (nil = not asked).
    @discardableResult
    func throwVisit(total: Int, dartsUsed: Int = 3, doubleDarts: Int? = nil) -> X01ThrowOutcome {
        let remaining = current.scores[current.currentPlayerIndex]
        let kind = visitKind(total: total)
        var sequence: [Dart]?

        switch kind {
        case .invalid:
            return .normal
        case .finish:
            sequence = VisitDecomposer.darts(total: total, count: dartsUsed, lastMustBeDouble: true)
                ?? VisitDecomposer.darts(total: total, count: 3, lastMustBeDouble: true)
        case .bust:
            // Needs an ordering that really busts, never an accidental checkout.
            sequence = VisitDecomposer.darts(total: total, count: 3, accept: { darts in
                var left = remaining
                for d in darts {
                    left -= d.points
                    if left < 0 || left == 1 || (left == 0 && !d.isDouble) { return true }
                    if left == 0 { return false }
                }
                return false
            })
        case .normal:
            sequence = VisitDecomposer.darts(total: total, count: 3)
        }
        guard let darts = sequence else { return .normal }

        if case .normal(let asked) = kind, asked, let k = doubleDarts {
            attemptOverride = (0..<3).map { $0 >= 3 - k }
        }
        defer { attemptOverride = nil }

        var last: X01ThrowOutcome = .normal
        batch {
            for dart in darts {
                last = throwDart(dart)
                if last != .normal { break }
            }
        }
        return last
    }

    /// Counts the leg, and either ends the match or sets up the next leg.
    private func finishLeg(_ state: inout X01State, winner: Int) -> X01ThrowOutcome {
        let team = state.mates(of: winner)
        for seat in team { state.legsWon[seat] += 1 }
        if state.legsWon[winner] >= state.legsToWin {
            for seat in team { state.setsWon[seat] += 1 }
            if state.setsWon[winner] >= state.setsToWin {
                state.winnerIndex = winner
                return .checkout
            }
            state.legsWon = state.players.map { _ in 0 }
        }
        state.leg += 1
        state.scores = state.players.indices.map { state.startScore($0) }
        state.currentTurnDarts = []
        // The throw to start moves on one player every leg.
        state.currentPlayerIndex = state.leg % state.players.count
        state.scoreAtTurnStart = state.scores[state.currentPlayerIndex]
        return .legWon
    }

    /// Ends the current player's turn, advancing to the next player.
    private func endTurn(_ state: inout X01State) {
        let playerIndex = state.currentPlayerIndex
        state.turnsCompleted[playerIndex] += 1
        state.currentTurnDarts = []
        let next = (playerIndex + 1) % state.players.count
        state.currentPlayerIndex = next
        state.scoreAtTurnStart = state.scores[next]
    }

    /// True if a hypothetical dart would bust the current player — used to
    /// dim the number pad button red for "would bust".
    func wouldBust(_ dart: Dart) -> Bool {
        let remaining = current.scores[current.currentPlayerIndex]
        let newRemaining = remaining - dart.points
        return newRemaining < 0 || newRemaining == 1 || (newRemaining == 0 && !dart.isDouble)
    }

    /// True if a hypothetical dart would be the exact checkout — used to make
    /// the button glow/pulse with "OUT ✓".
    func wouldCheckout(_ dart: Dart) -> Bool {
        let remaining = current.scores[current.currentPlayerIndex]
        return remaining - dart.points == 0 && dart.isDouble
    }
}
