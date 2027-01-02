import Foundation
import SwiftData

/// A local player profile. No account required — purely on-device. Lifetime
/// aggregates are updated incrementally when a `MatchRecord` is saved.
@Model
final class PlayerProfile {
    @Attribute(.unique) var id: UUID
    var name: String
    var createdAt: Date

    var totalMatchesPlayed: Int = 0
    var totalMatchesWon: Int = 0
    var totalDartsThrown: Int = 0
    var totalPointsScored: Int = 0
    var total180s: Int = 0
    var total140Plus: Int = 0
    var total100Plus: Int = 0
    var bestThreeDartAverage: Double = 0
    var bestCheckoutPoints: Int = 0
    var totalCheckoutAttempts: Int = 0
    var totalCheckoutHits: Int = 0
    var totalFirstNinePoints: Int = 0
    var totalFirstNineDarts: Int = 0
    /// Fewest darts ever used to complete a leg. `0` means "no record yet" —
    /// real values are always >= 1.
    var bestLegDarts: Int = 0
    /// Chosen colour as 0xRRGGBB. `0` means none chosen yet.
    var colorHex: Int = 0
    /// Small square JPEG from the photo library, if the player has a photo.
    @Attribute(.externalStorage) var photoData: Data? = nil
    /// Walk-on music: the file in `WalkOnStore`, the name to show for it, and
    /// the second it starts at.
    var walkOnFile: String? = nil
    var walkOnName: String? = nil
    var walkOnStart: Double = 0
    /// Double this player likes to finish on: 1-20, 25 for the bull, 0 for none.
    var favouriteDouble: Int = 0
    var favouriteDoubles: [Int] = []
    /// Darts nickname, shown with the name. Empty means none.
    var nickname: String = ""

    /// The favourite doubles, including the single one older builds saved.
    var favourites: [Int] {
        if !favouriteDoubles.isEmpty { return favouriteDoubles }
        return favouriteDouble > 0 ? [favouriteDouble] : []
    }

    init(name: String) {
        self.id = UUID()
        self.name = name
        self.createdAt = Date()
    }

    /// The lifetime numbers a match changes, so it can be taken back.
    struct Totals: Equatable {
        var played, won, darts, points, s180, s140, s100: Int
        var bestAverage: Double
        var bestCheckout, checkoutAttempts, checkoutHits, firstNinePoints, firstNineDarts, bestLeg: Int
    }

    var totals: Totals {
        get {
            Totals(
                played: totalMatchesPlayed, won: totalMatchesWon, darts: totalDartsThrown,
                points: totalPointsScored, s180: total180s, s140: total140Plus, s100: total100Plus,
                bestAverage: bestThreeDartAverage, bestCheckout: bestCheckoutPoints,
                checkoutAttempts: totalCheckoutAttempts, checkoutHits: totalCheckoutHits,
                firstNinePoints: totalFirstNinePoints, firstNineDarts: totalFirstNineDarts,
                bestLeg: bestLegDarts
            )
        }
        set {
            totalMatchesPlayed = newValue.played
            totalMatchesWon = newValue.won
            totalDartsThrown = newValue.darts
            totalPointsScored = newValue.points
            total180s = newValue.s180
            total140Plus = newValue.s140
            total100Plus = newValue.s100
            bestThreeDartAverage = newValue.bestAverage
            bestCheckoutPoints = newValue.bestCheckout
            totalCheckoutAttempts = newValue.checkoutAttempts
            totalCheckoutHits = newValue.checkoutHits
            totalFirstNinePoints = newValue.firstNinePoints
            totalFirstNineDarts = newValue.firstNineDarts
            bestLegDarts = newValue.bestLeg
        }
    }

    /// Works the lifetime numbers out again from the given matches, after one
    /// of them was deleted.
    func rebuild(from matches: [MatchRecord]) {
        totals = Totals(
            played: 0, won: 0, darts: 0, points: 0, s180: 0, s140: 0, s100: 0,
            bestAverage: 0, bestCheckout: 0, checkoutAttempts: 0, checkoutHits: 0,
            firstNinePoints: 0, firstNineDarts: 0, bestLeg: 0
        )
        let key = PlayerName.key(name)
        for match in matches {
            let stats = match.stats
            for (i, player) in match.playerNames.enumerated() where i < stats.count && PlayerName.key(player) == key {
                record(
                    stats: stats[i],
                    won: match.playerNames.count > 1 && match.dartLog.winningSeats(winner: match.winnerIndex).contains(i),
                    includeScoring: match.mode == .standard
                )
            }
        }
    }

    /// Folds a completed match's stats into this profile's lifetime aggregates.
    /// `includeScoring` is false for modes whose darts are not 501-style
    /// scoring darts (Cricket, Killer...); those only count as played/won.
    func record(stats: MatchStatistics, won: Bool, includeScoring: Bool = true) {
        totalMatchesPlayed += 1
        if won { totalMatchesWon += 1 }
        guard includeScoring else { return }
        totalDartsThrown += stats.dartsThrown
        totalPointsScored += stats.totalScoredPoints
        total180s += stats.oneEightys
        total140Plus += stats.oneFortyPlus
        total100Plus += stats.oneHundredPlus
        bestThreeDartAverage = max(bestThreeDartAverage, stats.threeDartAverage)
        bestCheckoutPoints = max(bestCheckoutPoints, stats.highestCheckout)
        totalCheckoutAttempts += stats.checkoutAttempts
        totalCheckoutHits += stats.checkoutHits
        totalFirstNinePoints += stats.firstNinePoints
        totalFirstNineDarts += stats.firstNineDarts
        if let legDarts = stats.bestLegDarts {
            bestLegDarts = bestLegDarts == 0 ? legDarts : min(bestLegDarts, legDarts)
        }
    }

    /// Lifetime 3-dart average across all recorded matches.
    var lifetimeThreeDartAverage: Double {
        totalDartsThrown > 0 ? Double(totalPointsScored) / Double(totalDartsThrown) * 3 : 0
    }

    /// Gets the checkout routes strong players take: a high average over all
    /// recorded matches, not one good night.
    var throwsStrongRoutes: Bool {
        totalDartsThrown >= 150 && lifetimeThreeDartAverage >= 65
    }

    /// Lifetime checkout percentage across all recorded matches.
    var lifetimeCheckoutPercentage: Double {
        totalCheckoutAttempts > 0 ? Double(totalCheckoutHits) / Double(totalCheckoutAttempts) * 100 : 0
    }

    /// Lifetime first-9 average across all recorded matches.
    var lifetimeFirstNineAverage: Double {
        totalFirstNineDarts > 0 ? Double(totalFirstNinePoints) / Double(totalFirstNineDarts) * 3 : 0
    }
}

/// A completed match, stored for the history/charts screen.
@Model
final class MatchRecord {
    @Attribute(.unique) var id: UUID
    var date: Date
    var modeRaw: String
    var playerNames: [String]
    var winnerIndex: Int?
    private var statsData: Data
    /// Full per-dart history for this match, so a detail screen can show a
    /// turn-by-turn breakdown later. Added after `statsData` existed, so
    /// defaults to empty for any match saved before this field existed.
    private var dartLogData: Data = Data()
    /// The day of the daily challenge this match was, if it was one.
    var dailyKey: String? = nil

    var mode: GameMode { GameMode(rawValue: modeRaw) ?? .standard }

    var stats: [MatchStatistics] {
        (try? JSONDecoder().decode([MatchStatistics].self, from: statsData)) ?? []
    }

    var dartLog: [DartLogEntry] {
        (try? JSONDecoder().decode([DartLogEntry].self, from: dartLogData)) ?? []
    }

    init(mode: GameMode, playerNames: [String], winnerIndex: Int?, stats: [MatchStatistics], dartLog: [DartLogEntry]) {
        self.id = UUID()
        self.date = Date()
        self.modeRaw = mode.rawValue
        self.playerNames = playerNames
        self.winnerIndex = winnerIndex
        self.statsData = (try? JSONEncoder().encode(stats)) ?? Data()
        self.dartLogData = (try? JSONEncoder().encode(dartLog)) ?? Data()
    }
}
