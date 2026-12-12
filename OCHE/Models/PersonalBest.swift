import Foundation

/// Records a player broke in one 301/501 match.
enum PersonalBest {
    /// What was beaten, most exciting first. A first-ever number is not a
    /// record: there has to be an old one to beat.
    static func records(stats: MatchStatistics, before: PlayerProfile.Totals) -> [String] {
        var result: [String] = []
        if before.bestCheckout > 0, stats.highestCheckout > before.bestCheckout {
            result.append("highest checkout \(stats.highestCheckout)")
        }
        if let darts = stats.bestLegDarts, before.bestLeg > 0, darts < before.bestLeg {
            result.append("best leg \(darts) darts")
        }
        if before.bestAverage > 0, stats.threeDartAverage > before.bestAverage {
            result.append(String(format: "best average %.1f", stats.threeDartAverage))
        }
        return result
    }
}
