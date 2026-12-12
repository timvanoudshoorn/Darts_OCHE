import XCTest
@testable import OCHE

/// Matches of several legs and sets.
final class LegsTests: XCTestCase {

    private let players = [GamePlayer(name: "A"), GamePlayer(name: "B")]
    private let doubleTop = Dart(value: 20, multiplier: .double)

    func testWinningALegStartsTheNextOneWithTheOtherPlayer() {
        let engine = X01Engine(players: players, startingScore: 40, legsToWin: 2)
        XCTAssertEqual(engine.throwDart(doubleTop), .legWon)
        XCTAssertNil(engine.winnerIndex)
        XCTAssertEqual(engine.legsWon, [1, 0])
        XCTAssertEqual(engine.scores, [40, 40])
        XCTAssertEqual(engine.currentPlayerIndex, 1)
    }

    func testEnoughLegsWinTheMatch() {
        let engine = X01Engine(players: players, startingScore: 40, legsToWin: 2)
        engine.throwDart(doubleTop)                          // A takes leg 1
        for _ in 0..<3 { engine.throwDart(Dart(value: 0, multiplier: .single)) }  // B misses
        XCTAssertEqual(engine.throwDart(doubleTop), .checkout)
        XCTAssertEqual(engine.winnerIndex, 0)
    }

    func testASetResetsTheLegCount() {
        let engine = X01Engine(players: players, startingScore: 40, legsToWin: 1, setsToWin: 2)
        XCTAssertEqual(engine.throwDart(doubleTop), .legWon)
        XCTAssertEqual(engine.setsWon, [1, 0])
        XCTAssertEqual(engine.legsWon, [0, 0])
    }

    func testUndoBringsBackTheFinishedLeg() {
        let engine = X01Engine(players: players, startingScore: 40, legsToWin: 2)
        engine.throwDart(doubleTop)
        engine.undo()
        XCTAssertEqual(engine.leg, 0)
        XCTAssertEqual(engine.legsWon, [0, 0])
        XCTAssertEqual(engine.currentPlayerIndex, 0)
    }

    func testBestLegOnlyCountsTheLegThatWasWon() {
        let engine = X01Engine(players: players, startingScore: 40, legsToWin: 2)
        // Leg 1: A misses three, B checks out. Leg 2: B starts and misses.
        for _ in 0..<3 { engine.throwDart(Dart(value: 0, multiplier: .single)) }
        engine.throwDart(doubleTop)
        for _ in 0..<3 { engine.throwDart(Dart(value: 0, multiplier: .single)) }
        engine.throwDart(doubleTop)                          // A checks out leg 2
        XCTAssertEqual(MatchStatistics.compute(from: engine.dartLog, playerIndex: 0).bestLegDarts, 1)
    }

    func testSetupsSavedByOlderBuildsStillLoad() throws {
        var old = GameLaunchConfig()
        old.startingScore = 301
        let data = try JSONEncoder().encode(old)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("LegsToWin"))
        let loaded = try JSONDecoder().decode(GameLaunchConfig.self, from: data)
        XCTAssertEqual(loaded.legsToWin, 1)
        XCTAssertEqual(loaded.setsToWin, 1)
    }
}
