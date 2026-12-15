import Foundation

/// How it is decided who throws first.
enum StartMethod: String, Codable, Hashable, CaseIterable {
    case bullOff, coinToss, random, inOrder

    var title: String {
        switch self {
        case .bullOff: return "Bull Off"
        case .coinToss: return "Coin Toss"
        case .random: return "Random"
        case .inOrder: return "In Order"
        }
    }

    var explanation: String {
        switch self {
        case .bullOff: return "Everyone throws one dart at the bull. Closest starts."
        case .coinToss: return "Pick heads or tails, then flip the coin."
        case .random: return "The app picks who starts."
        case .inOrder: return "Drag the players above into the order you want."
        }
    }

    var icon: String {
        switch self {
        case .bullOff: return "target"
        case .coinToss: return "circle.lefthalf.filled"
        case .random: return "dice.fill"
        case .inOrder: return "list.number"
        }
    }

    /// The choices that make sense for this match. Empty when there is nothing
    /// to decide: playing alone, or the 170 drill where nobody wins.
    static func options(mode: GameMode, players: Int, hasBot: Bool) -> [StartMethod] {
        guard players > 1, !mode.isPractice else { return [] }
        return allCases.filter { method in
            switch method {
            case .bullOff: return !hasBot        // the computer cannot tap the board
            case .coinToss: return players == 2  // a coin has two sides
            case .random, .inOrder: return true
            }
        }
    }

    /// The remembered choice, or the closest one that works for this match.
    static func resolve(_ wanted: StartMethod, mode: GameMode, players: Int, hasBot: Bool) -> StartMethod {
        let allowed = options(mode: mode, players: players, hasBot: hasBot)
        if allowed.contains(wanted) { return wanted }
        return allowed.isEmpty ? .inOrder : .random
    }
}
