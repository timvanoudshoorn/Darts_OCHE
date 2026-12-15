import XCTest
import SwiftData
@testable import OCHE

final class QualityOfLifeTests: XCTestCase {

    private let t20 = Dart(value: 20, multiplier: .triple)

    private func engine() -> X01Engine {
        X01Engine(players: [GamePlayer(name: "Ann"), GamePlayer(name: "Bob")], startingScore: 501)
    }

    // MARK: Checkout routes

    func testRoutesThatNoLongerFitTheTurnAreHidden() {
        XCTAssertTrue(CheckoutTable.routes(for: 100, dartsLeft: 1).isEmpty)
        XCTAssertEqual(CheckoutTable.routes(for: 100, dartsLeft: 2).first?.labels, ["T20", "D20"])
        XCTAssertEqual(CheckoutTable.routes(for: 40, dartsLeft: 1).first?.labels, ["D20"])
    }

    func testFavouriteDoubleComesFirst() {
        XCTAssertEqual(CheckoutTable.routes(for: 80, favourites: [16]).first?.labels, ["T16", "D16"])
        XCTAssertEqual(CheckoutTable.routes(for: 80).first, CheckoutTable.suggestion(for: 80))
    }

    func testFavouriteDoubleNeverCostsAnExtraDart() {
        XCTAssertEqual(CheckoutTable.routes(for: 40, favourites: [16]).first?.labels, ["D20"])
    }

    // MARK: Scorecard

    func testScorecardCountsDown() {
        let game = engine()
        for _ in 0..<3 { game.throwDart(t20) }
        for _ in 0..<3 { game.throwDart(.miss) }
        game.throwDart(t20)

        let ann = Scorecard.visits(in: game.dartLog, player: 0, leg: 0, startingScore: 501)
        XCTAssertEqual(ann.map(\.scored), [180, 60])
        XCTAssertEqual(ann.map(\.left), [321, 261])
        let bob = Scorecard.visits(in: game.dartLog, player: 1, leg: 0, startingScore: 501)
        XCTAssertEqual(bob.map(\.left), [501])
    }

    // MARK: Personal bests

    func testRecordNeedsAnOldNumberToBeat() {
        let game = engine()
        for _ in 0..<3 { game.throwDart(t20) }
        let stats = MatchStatistics.compute(from: game.dartLog, playerIndex: 0)
        var before = PlayerProfile.Totals(
            played: 0, won: 0, darts: 0, points: 0, s180: 0, s140: 0, s100: 0,
            bestAverage: 0, bestCheckout: 0, checkoutAttempts: 0, checkoutHits: 0,
            firstNinePoints: 0, firstNineDarts: 0, bestLeg: 0
        )
        XCTAssertTrue(PersonalBest.records(stats: stats, before: before).isEmpty)
        before.bestAverage = 60
        XCTAssertEqual(PersonalBest.records(stats: stats, before: before), ["best average 180.0"])
    }

    // MARK: Backup

    @MainActor
    func testRestoreAddsOnlyWhatIsMissing() throws {
        let container = try ModelContainer(
            for: PlayerProfile.self, MatchRecord.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = container.mainContext
        let game = engine()
        for _ in 0..<3 { game.throwDart(t20) }
        let stats = [0, 1].map { MatchStatistics.compute(from: game.dartLog, playerIndex: $0) }
        let backup = Backup(
            players: [Backup.Player(name: "Ann", createdAt: Date(), colorHex: 0, photo: nil, favouriteDouble: 16)],
            matches: [Backup.Match(id: UUID(), date: Date(), mode: GameMode.standard.rawValue, playerNames: ["Ann", "Bob"], winnerIndex: 0, stats: stats, darts: game.dartLog)]
        )
        let read = try Backup.decode(backup.encoded())

        let first = try read.restore(into: context)
        XCTAssertEqual(first.matches, 1)
        XCTAssertEqual(first.players, 1)

        let again = try read.restore(into: context)
        XCTAssertEqual(again.matches, 0)
        XCTAssertEqual(again.players, 0)

        let ann = try XCTUnwrap(context.fetch(FetchDescriptor<PlayerProfile>()).first)
        XCTAssertEqual(ann.totalMatchesWon, 1)
        XCTAssertEqual(ann.favouriteDouble, 16)
    }
}
