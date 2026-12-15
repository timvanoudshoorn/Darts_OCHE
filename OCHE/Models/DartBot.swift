import Foundation

/// How good the computer opponent throws.
enum BotLevel: Int, Codable, Hashable, CaseIterable {
    case easy = 1, medium, hard, pro

    var title: String {
        switch self {
        case .easy: return "Easy"
        case .medium: return "Medium"
        case .hard: return "Hard"
        case .pro: return "Pro"
        }
    }

    /// How far its darts typically land from where it aims, in millimetres.
    var spread: Double {
        switch self {
        case .easy: return 45
        case .medium: return 27
        case .hard: return 17
        case .pro: return 9
        }
    }
}

/// The computer opponent in 301/501. It aims like a player would, then its
/// dart lands somewhere around that spot on a real-sized board.
enum DartBot {
    static let name = "Computer"

    // Board radii in millimetres.
    private static let bullRadius = 6.35
    private static let outerBullRadius = 15.9
    private static let tripleRing = 99.0...107.0
    private static let doubleRing = 162.0...170.0

    static func dart(remaining: Int, dartsLeft: Int, level: BotLevel) -> Dart {
        var generator = SystemRandomNumberGenerator()
        return dart(remaining: remaining, dartsLeft: dartsLeft, level: level, using: &generator)
    }

    static func dart<G: RandomNumberGenerator>(remaining: Int, dartsLeft: Int, level: BotLevel, using generator: inout G) -> Dart {
        let spot = point(of: target(remaining: remaining, dartsLeft: dartsLeft))
        // Box-Muller: a bell-shaped scatter in both directions.
        let u = Double.random(in: 0.000001...1, using: &generator)
        let angle = Double.random(in: 0..<(2 * .pi), using: &generator)
        let distance = level.spread * (-2 * log(u)).squareRoot()
        return dart(atX: spot.x + distance * cos(angle), y: spot.y + distance * sin(angle))
    }

    /// What to aim at with this score left.
    static func target(remaining: Int, dartsLeft: Int) -> Dart {
        if remaining == 50, dartsLeft == 1 { return Dart(value: 25, multiplier: .double) }
        if remaining <= 40 {
            if remaining % 2 == 0 { return Dart(value: remaining / 2, multiplier: .double) }
            // Odd: take off a single that leaves a comfortable double.
            let leave = [32, 16, 8, 4, 2].first { $0 < remaining } ?? 2
            return Dart(value: max(1, remaining - leave))
        }
        if let route = CheckoutTable.routes(for: remaining, dartsLeft: dartsLeft).first,
           let first = route.labels.first.flatMap(dart(label:)) {
            return first
        }
        if let setup = CheckoutTable.setup(for: remaining, dartsLeft: dartsLeft),
           let aim = dart(label: setup.label) {
            return aim
        }
        if remaining <= 60 { return Dart(value: remaining - 40) }
        return Dart(value: 20, multiplier: .triple)
    }

    /// Reads a checkout-table label such as "T20", "D Bull" or "S5".
    static func dart(label: String) -> Dart? {
        if label == "D Bull" { return Dart(value: 25, multiplier: .double) }
        if label == "Bull" { return Dart(value: 25) }
        guard let first = label.first, let value = Int(label.dropFirst()) else { return nil }
        switch first {
        case "T": return Dart(value: value, multiplier: .triple)
        case "D": return Dart(value: value, multiplier: .double)
        case "S": return Dart(value: value)
        default: return nil
        }
    }

    /// The middle of the area a dart is aimed at. x runs right, y up.
    static func point(of target: Dart) -> (x: Double, y: Double) {
        if target.isBull { return (0, target.multiplier == .double ? 0 : 11) }
        let index = Dartboard.segmentOrder.firstIndex(of: target.value) ?? 0
        let radius: Double
        switch target.multiplier {
        case .single: radius = 135
        case .double: radius = 166
        case .triple: radius = 103
        }
        let angle = Double(index) * 18 * .pi / 180   // clockwise from the top
        return (radius * sin(angle), radius * cos(angle))
    }

    /// What a dart landing at this spot scores.
    static func dart(atX x: Double, y: Double) -> Dart {
        let radius = (x * x + y * y).squareRoot()
        if radius <= bullRadius { return Dart(value: 25, multiplier: .double) }
        if radius <= outerBullRadius { return Dart(value: 25) }
        if radius > doubleRing.upperBound { return Dart(value: 0) }
        var degrees = atan2(x, y) * 180 / .pi
        if degrees < 0 { degrees += 360 }
        let value = Dartboard.segmentOrder[Int((degrees + 9) / 18) % 20]
        if tripleRing.contains(radius) { return Dart(value: value, multiplier: .triple) }
        if doubleRing.contains(radius) { return Dart(value: value, multiplier: .double) }
        return Dart(value: value)
    }
}
