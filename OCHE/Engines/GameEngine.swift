import SwiftUI

/// A player participating in a match. Lightweight value type — persisted stats
/// live in `PlayerProfile` (SwiftData) and are looked up via `profileID`.
struct GamePlayer: Codable, Equatable, Hashable, Identifiable {
    var id: UUID = UUID()
    var name: String
    var profileID: UUID? = nil
    /// Set for the computer opponent.
    var botLevel: BotLevel? = nil
    /// 0 or 1 in a team match; `nil` when everyone plays for themselves.
    var team: Int? = nil
}

/// One dart thrown during a match, tagged with who threw it and when.
/// Engines append to a `dartLog` inside their `State` so that undo (which
/// restores the whole state) automatically restores the log too, and so the
/// stats engine can recompute everything from scratch at any point.
struct DartLogEntry: Codable, Equatable {
    var playerIndex: Int
    var turnIndex: Int
    var dart: Dart
    /// True if this dart busted the turn (mode-specific meaning, e.g. x01 overshoot).
    var isBust: Bool = false
    /// True if this dart was thrown while the player's remaining score was a
    /// possible checkout (≤170 and a valid double-out exists) — used for
    /// checkout percentage.
    var isCheckoutAttempt: Bool = false
    /// True if this dart resulted in the player finishing (winning the leg).
    var isCheckoutHit: Bool = false
    /// Which leg of a match this dart belongs to, counting from 0. `nil` in
    /// modes without legs and in matches saved before legs existed.
    var leg: Int? = nil
    /// What was being aimed at, where that is not the board as a whole: the
    /// double being practised, or the finish asked by the checkout trainer.
    var target: Int? = nil
    /// Team matches only, on the dart that finished a leg: everyone who won it.
    var winningSeats: [Int]? = nil
}

extension Array where Element == Int {
    /// The head start of player `index`; nothing when not listed.
    func headStart(_ index: Int) -> Int { indices.contains(index) ? self[index] : 0 }
}

extension Array where Element == DartLogEntry {
    /// Everyone who won the match: the winner, and in a team match the
    /// winner's team mates.
    func winningSeats(winner: Int?) -> [Int] {
        guard let winner else { return [] }
        if let seats = last(where: \.isCheckoutHit)?.winningSeats, seats.contains(winner) { return seats }
        return [winner]
    }

    /// Groups one player's entries into turns, preserving encounter order —
    /// the same grouping `MatchStatistics.compute` uses, shared so a match's
    /// computed stats and its turn-by-turn history view can never disagree
    /// about where turn boundaries fall.
    func groupedByTurn(playerIndex: Int) -> [(turnIndex: Int, darts: [DartLogEntry])] {
        let entries = filter { $0.playerIndex == playerIndex }
        var turnOrder: [Int] = []
        var turnDarts: [Int: [DartLogEntry]] = [:]
        for entry in entries {
            if turnDarts[entry.turnIndex] == nil {
                turnDarts[entry.turnIndex] = []
                turnOrder.append(entry.turnIndex)
            }
            turnDarts[entry.turnIndex]!.append(entry)
        }
        return turnOrder.map { ($0, turnDarts[$0]!) }
    }
}

/// Drives the center-screen popup ("OUT ✓", "Triple 20 / 60 pts", "Busted!", "Halved!"...).
/// Popups are purely informational/non-blocking — the UI auto-dismisses them and the
/// player can keep tapping immediately.
struct PopupEvent: Identifiable, Equatable {
    enum Kind: Equatable {
        case info
        case success
        case checkout
        case bust
        case halved
        case danger
    }

    let id = UUID()
    var title: String
    var subtitle: String? = nil
    var icon: String
    var kind: Kind
    var color: Color

    static func dartHit(_ dart: Dart, accent: Color) -> PopupEvent {
        switch (dart.value, dart.multiplier) {
        case (25, .double):
            return PopupEvent(title: "Double Bull", subtitle: "50 points", icon: "scope", kind: .success, color: Theme.double)
        case (25, _):
            return PopupEvent(title: "Bull", subtitle: "25 points", icon: "scope", kind: .info, color: Theme.single)
        case (_, .triple):
            return PopupEvent(title: "Triple \(dart.value)", subtitle: "\(dart.points) pts", icon: "burst.fill", kind: .success, color: Theme.triple)
        case (_, .double):
            return PopupEvent(title: "Double \(dart.value)", subtitle: "\(dart.points) pts", icon: "burst.fill", kind: .success, color: Theme.double)
        default:
            return PopupEvent(title: "\(dart.points) pts", subtitle: nil, icon: "circle.fill", kind: .info, color: accent)
        }
    }

    static func checkout(remaining: Int = 0) -> PopupEvent {
        PopupEvent(title: "OUT", subtitle: "Checkout!", icon: "checkmark.seal.fill", kind: .checkout, color: Theme.scoreCheckout)
    }

    static func bust() -> PopupEvent {
        PopupEvent(title: "Busted!", subtitle: "Score reverts to start of turn", icon: "xmark.octagon.fill", kind: .bust, color: Theme.bust)
    }

    static func halved(newScore: Int) -> PopupEvent {
        PopupEvent(title: "Halved!", subtitle: "Score now \(newScore)", icon: "divide.circle.fill", kind: .halved, color: Theme.modeHalveIt)
    }

    static func turnDone(next playerName: String) -> PopupEvent {
        PopupEvent(title: "Turn Done", subtitle: "Next: \(playerName)", icon: "arrow.right.circle.fill", kind: .info, color: Theme.glowSky)
    }

    static func draw() -> PopupEvent {
        PopupEvent(title: "Draw", subtitle: "Shared top score", icon: "equal.circle.fill", kind: .info, color: Theme.textPrimary)
    }

    static func gameOver(winner: String) -> PopupEvent {
        PopupEvent(title: "Game Over", subtitle: "\(winner) wins!", icon: "trophy.fill", kind: .checkout, color: Theme.scoreCheckout)
    }
}

/// Base class providing a generic, per-mutation snapshot stack so every engine
/// gets robust multi-step undo "for free": each call to `mutate` pushes a full
/// copy of the previous state before applying the change, and `undo()` restores
/// it exactly — including every score, log entry, and stat-affecting field.
///
/// `State` must be a value type (struct) conforming to `Codable & Equatable` so
/// snapshots are cheap, independent copies.
class GameEngineBase<State: Codable & Equatable>: ObservableObject {
    @Published private(set) var state: State
    @Published private(set) var canUndo: Bool = false

    /// Snapshot taken before every dart/mutation. Capped to avoid unbounded growth.
    private var history: [State] = []
    private let maxHistory = 400

    init(initialState: State) {
        self.state = initialState
    }

    /// Apply a mutation to the state, automatically snapshotting the prior
    /// state first so it can be perfectly restored via `undo()`.
    func mutate(_ block: (inout State) -> Void) {
        history.append(state)
        if history.count > maxHistory { history.removeFirst() }
        var newState = state
        block(&newState)
        state = newState
        canUndo = !history.isEmpty
    }

    /// Runs `block` (which may call `mutate` several times, e.g. one per dart of
    /// a typed-in visit) and folds all of it into a single undo step.
    func batch(_ block: () -> Void) {
        let before = history.count
        block()
        if history.count > before + 1 {
            history.removeSubrange((before + 1)...)
        }
        canUndo = !history.isEmpty
    }

    /// Restore the state to exactly how it was before the last `mutate` call.
    /// Returns `false` if there is nothing to undo.
    @discardableResult
    func undo() -> Bool {
        guard let previous = history.popLast() else { return false }
        state = previous
        canUndo = !history.isEmpty
        return true
    }

    /// Read-only access for views; subclasses expose typed computed properties
    /// on top of this.
    var current: State { state }

    /// Replaces the state with a saved one. There is no undo past this point.
    func restore(_ saved: State) {
        state = saved
        resetHistory()
    }

    func resetHistory() {
        history.removeAll()
        canUndo = false
    }
}
