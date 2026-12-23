import SwiftUI

/// All supported game modes, each with its own accent color and home-screen presentation.
enum GameMode: String, CaseIterable, Identifiable, Codable {
    case aroundTheClock
    case standard
    case cricket
    case countUp
    case killer
    case halveIt
    case practice170
    case barney
    case doubles
    case checkoutTrainer

    /// The groups of the game chooser, in the order shown.
    enum Category: String, CaseIterable {
        case classic = "Classic"
        case party = "Party"
        case practice = "Practice"

        var modes: [GameMode] {
            switch self {
            case .classic: return [.standard, .cricket]
            case .party: return [.barney, .killer, .halveIt, .countUp, .aroundTheClock]
            case .practice: return [.checkoutTrainer, .doubles, .practice170]
            }
        }
    }

    /// Modes where a game is a session to beat yourself in: no draw when there
    /// is no single winner.
    var isPractice: Bool { [.practice170, .doubles, .checkoutTrainer].contains(self) }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aroundTheClock: return "Around the Clock"
        case .standard: return "Standard Darts"
        case .cricket: return "Cricket"
        case .countUp: return "Count-Up"
        case .killer: return "Killer"
        case .halveIt: return "Halve-It"
        case .practice170: return "170 Practice"
        case .barney: return "Barney Challenge"
        case .doubles: return "Doubles Practice"
        case .checkoutTrainer: return "Checkout Trainer"
        }
    }

    var subtitle: String {
        switch self {
        case .aroundTheClock: return "Race from 1 to 20 (+ Bull)"
        case .standard: return "170 to 701 · Double-out"
        case .cricket: return "15-20 + Bull, close & score"
        case .countUp: return "Most points after the last round"
        case .killer: return "Last player standing"
        case .halveIt: return "Hit the target or lose half"
        case .practice170: return "WDA team checkout drill"
        case .barney: return "20 down to 15, then the bull"
        case .doubles: return "Find your weakest double"
        case .checkoutTrainer: return "Random finishes to take out"
        }
    }

    var accentColor: Color {
        switch self {
        case .aroundTheClock: return Theme.modeAroundClock
        case .standard: return Theme.modeStandard
        case .cricket: return Theme.modeCricket
        case .countUp: return Theme.modeCountUp
        case .killer: return Theme.modeKiller
        case .halveIt: return Theme.modeHalveIt
        case .practice170: return Theme.modePractice170
        case .barney: return Theme.modeHalveIt
        case .doubles: return Theme.modeAroundClock
        case .checkoutTrainer: return Theme.modeCountUp
        }
    }

    var icon: String {
        switch self {
        case .aroundTheClock: return "clock.fill"        // 1 → 20 round the board
        case .standard: return "target"                  // the classic countdown
        case .cricket: return "multiply.circle.fill"     // a circled X = a closed number
        case .countUp: return "chart.line.uptrend.xyaxis" // score climbs each round
        case .killer: return "scope"                     // hunt your rivals' numbers
        case .halveIt: return "divide.circle.fill"       // miss and your score is halved
        case .practice170: return "figure.archery"       // checkout practice
        case .barney: return "crown.fill"
        case .doubles: return "circle.circle"
        case .checkoutTrainer: return "checkmark.seal.fill"
        }
    }

    /// Minimum / maximum number of players supported by this mode.
    var playerRange: ClosedRange<Int> {
        switch self {
        case .killer: return 2...8
        case .practice170: return 1...8
        case .barney: return 2...8
        default: return 1...8
        }
    }
}
