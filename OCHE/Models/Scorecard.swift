import Foundation

/// The written scorecard of a 301/501 match: what each visit scored and what
/// it left, worked out from the dart log.
enum Scorecard {
    struct Visit: Equatable, Identifiable {
        /// Visit number within the leg, from 1.
        var id: Int
        var scored: Int
        var left: Int
        var isBust: Bool
        var isCheckout: Bool
    }

    static func visits(in log: [DartLogEntry], player: Int, leg: Int, startingScore: Int) -> [Visit] {
        let turns = log.filter { ($0.leg ?? 0) == leg }.groupedByTurn(playerIndex: player)
        var left = startingScore
        return turns.enumerated().map { index, turn in
            let bust = turn.darts.contains { $0.isBust }
            let scored = bust ? 0 : turn.darts.reduce(0) { $0 + $1.dart.points }
            left -= scored
            return Visit(
                id: index + 1,
                scored: scored,
                left: left,
                isBust: bust,
                isCheckout: turn.darts.contains { $0.isCheckoutHit }
            )
        }
    }
}
