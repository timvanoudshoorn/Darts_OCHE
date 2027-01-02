import Foundation

/// How scores are typed in during a match.
enum InputMode: String, Codable, Hashable, CaseIterable {
    /// Tap every dart on the number pad (what the app has always done).
    case perDart
    /// Type the total of the three darts, then answer a follow-up question
    /// where it matters (darts used to finish, darts thrown at a double).
    case visitTotal

    var title: String {
        switch self {
        case .perDart: return "Per Dart"
        case .visitTotal: return "Visit Total"
        }
    }
}

/// All the configuration a `SetupView` can collect, regardless of mode.
/// The relevant subset is read by `GameRouterView` to build the engine for
/// the chosen `GameMode`.
struct GameLaunchConfig: Hashable, Codable {
    var players: [GamePlayer] = []

    /// How each player enters scores (by index into `players`). Anyone not
    /// listed uses `inputMode`. Can be changed mid-game from the game screen.
    var inputMode: InputMode = .perDart
    var playerInputModes: [InputMode] = []

    func inputMode(forPlayer index: Int) -> InputMode {
        index < playerInputModes.count ? playerInputModes[index] : inputMode
    }

    /// A computer opponent that joins after the people (301/501 only).
    var botLevel: BotLevel? = nil
    /// Set when this match is part of a tournament: which bracket match.
    var tournamentMatch: Int? = nil
    /// Set when continuing a saved match (`SavedMatch.id`).
    var resumeID: UUID? = nil

    /// How the first thrower is decided. Optional so setups remembered by
    /// older builds still decode.
    var startMethod: StartMethod? = nil

    /// Puts the players in a new order; their input modes move along.
    mutating func reorder(_ order: [Int]) {
        let modes = players.indices.map { inputMode(forPlayer: $0) }
        playerInputModes = order.map { modes[$0] }
        if let starts = storedHandicaps {
            storedHandicaps = order.map { starts.headStart($0) }
        }
        players = order.map { players[$0] }
    }

    /// Two teams with a shared score (301/501). Optional so setups remembered
    /// by older builds still decode.
    var teamPlay: Bool? = nil

    /// Teams need an even number of people, at least two a side.
    static func canPlayTeams(people: Int, hasBot: Bool) -> Bool {
        people >= 4 && people % 2 == 0 && !hasBot
    }

    /// The same match with the teams throwing in turn, whoever starts.
    func alternatingTeams() -> GameLaunchConfig {
        guard let first = players.first?.team else { return self }
        let own = players.indices.filter { players[$0].team == first }
        let other = players.indices.filter { players[$0].team != first }
        guard own.count == other.count else { return self }
        var next = self
        next.reorder(zip(own, other).flatMap { [$0, $1] })
        return next
    }

    /// Fills the seats: the named people, then the computer if it plays.
    mutating func seat(_ names: [String], inputModes: [InputMode]) {
        players = names.map { GamePlayer(name: $0) }
        playerInputModes = inputModes
        if teamPlay == true, Self.canPlayTeams(people: names.count, hasBot: botLevel != nil) {
            for i in players.indices { players[i].team = i % 2 }
        }
        if let botLevel {
            players.append(GamePlayer(name: DartBot.name, botLevel: botLevel))
            playerInputModes.append(.perDart)
        }
    }

    /// Same match, but the second player throws first and the first player
    /// moves to the back. Input modes move along with their players.
    func rotatedStarter() -> GameLaunchConfig {
        guard players.count > 1 else { return self }
        var next = self
        next.resumeID = nil
        next.players = Array(players.dropFirst()) + [players[0]]
        let modes = players.indices.map { inputMode(forPlayer: $0) }
        next.playerInputModes = Array(modes.dropFirst()) + [modes[0]]
        if storedHandicaps != nil {
            let starts = players.indices.map { handicaps.headStart($0) }
            next.storedHandicaps = Array(starts.dropFirst()) + [starts[0]]
        }
        return next
    }

    /// Head start per player (by index): points, numbers or lives, depending
    /// on the game. Negative points put a player behind.
    var storedHandicaps: [Int]? = nil
    var handicaps: [Int] {
        get { storedHandicaps ?? [] }
        set { storedHandicaps = newValue.contains { $0 != 0 } ? newValue : nil }
    }

    /// Counts rematches, so each one gets a fresh screen and engine.
    var rematch: Int? = nil
    /// Set for today's daily challenge (see `DailyChallenge`).
    var dailyKey: String? = nil
    /// Doubles practice: the double to start on (1-20, 25 for the bull).
    var storedDoubleTarget: Int? = nil
    var doubleTarget: Int {
        get { storedDoubleTarget ?? 20 }
        set { storedDoubleTarget = newValue }
    }
    /// Checkout trainer: the highest finish asked.
    var storedMaxFinish: Int? = nil
    var maxFinish: Int {
        get { storedMaxFinish ?? 100 }
        set { storedMaxFinish = newValue }
    }

    // Standard Darts
    var startingScore: Int = 501
    /// Optional so setups remembered by older builds still decode.
    var storedLegsToWin: Int? = nil
    var storedSetsToWin: Int? = nil
    var legsToWin: Int {
        get { storedLegsToWin ?? 1 }
        set { storedLegsToWin = newValue }
    }
    var setsToWin: Int {
        get { storedSetsToWin ?? 1 }
        set { storedSetsToWin = newValue }
    }

    // Around the Clock
    var finishOnBull: Bool = true
    var multipliersCount: Bool = true
    var reverse: Bool = false

    // Cricket
    var cutThroat: Bool = false

    // Count-Up
    var totalRounds: Int = 7

    // Killer
    var startingLives: Int = 3
}
