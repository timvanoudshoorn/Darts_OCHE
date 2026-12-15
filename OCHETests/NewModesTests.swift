import XCTest
@testable import OCHE

final class NewModesTests: XCTestCase {

    private func players(_ count: Int) -> [GamePlayer] {
        (1...count).map { GamePlayer(name: "P\($0)") }
    }

    func testBarneyScoresOnlyTheRoundsNumber() {
        let engine = BarneyEngine(players: players(2))
        engine.throwDart(Dart(value: 20))
        engine.throwDart(Dart(value: 19, multiplier: .triple))
        XCTAssertEqual(engine.throwDart(Dart(value: 20, multiplier: .triple)), .turnComplete(points: 4))
        XCTAssertEqual(engine.scores, [4, 0])
        XCTAssertEqual(engine.currentPlayerIndex, 1)
        XCTAssertEqual(engine.target, 20)
    }

    func testBarneyEndsAfterTheBullRound() {
        let engine = BarneyEngine(players: players(2))
        for _ in BarneyState.targets {
            engine.throwDart(Dart(value: engine.target))
            engine.throwDart(.miss)
            engine.throwDart(.miss)
            for _ in 0..<3 { engine.throwDart(.miss) }
        }
        XCTAssertTrue(engine.isGameOver)
        XCTAssertEqual(engine.scores, [7, 0])
        XCTAssertEqual(engine.winnerIndex, 0)
    }

    func testDoublesCountsHitsAndStopsAtTheTurnLimit() {
        let engine = DoublesEngine(players: players(1), target: 16, turnLimit: 1)
        engine.throwDart(hit: true)
        engine.throwDart(hit: false)
        engine.throwDart(hit: false)
        XCTAssertTrue(engine.isSessionOver)
        XCTAssertEqual(engine.hits, [1])
        XCTAssertEqual(engine.attempts, [3])
    }

    func testTrainerNeedsADoubleAndMovesOn() {
        let engine = TrainerEngine(players: players(1), finishes: [40, 32])
        XCTAssertEqual(engine.throwDart(Dart(value: 20, multiplier: .double)), .success)
        XCTAssertEqual(engine.remaining, 32)
        XCTAssertEqual(engine.throwDart(Dart(value: 16, multiplier: .triple)), .fail)
        XCTAssertTrue(engine.isGameOver)
        XCTAssertEqual(engine.successes, [1])
    }

    func testTrainerFinishesAreTheSameForTheSameSeed() {
        let first = TrainerEngine.finishes(count: 5, maxFinish: 100, seed: 7)
        XCTAssertEqual(first, TrainerEngine.finishes(count: 5, maxFinish: 100, seed: 7))
        XCTAssertEqual(first.count, 5)
        XCTAssertTrue(first.allSatisfy { CheckoutTable.isCheckoutPossible($0) && $0 <= 100 })
    }

    func testDoubleQuestionOnlyWhenItCouldHaveBeenAimedAt() {
        // 160 cannot be on a double yet, 40 can, and 100 down to 40 too.
        XCTAssertFalse(X01Engine.couldHaveThrownAtDouble(remaining: 160, scored: 60))
        XCTAssertFalse(X01Engine.couldHaveThrownAtDouble(remaining: 100, scored: 20))
        XCTAssertTrue(X01Engine.couldHaveThrownAtDouble(remaining: 100, scored: 60))
        XCTAssertTrue(X01Engine.couldHaveThrownAtDouble(remaining: 40, scored: 0))
    }

    func testHandicapChangesTheStart() {
        let engine = X01Engine(players: players(2), startingScore: 501, handicaps: [0, 100])
        XCTAssertEqual(engine.remaining(for: 0), 501)
        XCTAssertEqual(engine.remaining(for: 1), 401)
    }

    func testFewestDartsIsKeptPerStartingScore() {
        let engine = X01Engine(players: players(1), startingScore: 170)
        engine.throwDart(Dart(value: 20, multiplier: .triple))
        engine.throwDart(Dart(value: 20, multiplier: .triple))
        engine.throwDart(Dart(value: 25, multiplier: .double))
        let match = MatchSummary(mode: .standard, date: Date(), playerNames: ["P1"], log: engine.dartLog)
        XCTAssertEqual(FinishStats.best(for: "P1", in: [match]), [.x01(170): 3])
    }
}
