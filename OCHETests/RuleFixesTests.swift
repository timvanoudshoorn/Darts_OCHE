import XCTest
@testable import OCHE

/// Regression tests for the rule fixes from the full app review.
final class RuleFixesTests: XCTestCase {

    private func players(_ count: Int) -> [GamePlayer] {
        (1...count).map { GamePlayer(name: "P\($0)") }
    }

    // MARK: X01

    func testCheckoutAttemptsCountOnlyDartsAtADouble() {
        let engine = X01Engine(players: players(1), startingScore: 100)
        engine.throwDart(Dart(value: 20, multiplier: .triple))   // from 100: not at a double
        engine.throwDart(Dart(value: 20, multiplier: .single))   // from 40: at a double
        let attempts = engine.dartLog.map(\.isCheckoutAttempt)
        XCTAssertEqual(attempts, [false, true])
    }

    func testTypedTotalThatReachesZeroWithoutADoubleIsABust() {
        let engine = X01Engine(players: players(2), startingScore: 159)
        XCTAssertEqual(engine.visitKind(total: 159), .bust)
        XCTAssertEqual(engine.throwVisit(total: 159), .bust)
        XCTAssertEqual(engine.remaining(for: 0), 159)
        XCTAssertEqual(engine.currentPlayerIndex, 1)
    }

    func testTypedFinishEndsTheGame() {
        let engine = X01Engine(players: players(2), startingScore: 100)
        XCTAssertEqual(engine.visitKind(total: 100), .finish)
        XCTAssertEqual(engine.throwVisit(total: 100, dartsUsed: 2), .checkout)
        XCTAssertTrue(engine.isGameOver)
        XCTAssertEqual(engine.winnerIndex, 0)
    }

    // MARK: 170 practice

    func testPractice170BustEndsTheTurn() {
        let engine = Practice170Engine(players: players(2))
        engine.throwDart(Dart(value: 20, multiplier: .triple))   // 110
        let outcome = engine.throwDart(Dart(value: 20, multiplier: .triple))  // 50
        XCTAssertEqual(outcome, .normal)
        XCTAssertEqual(engine.throwDart(Dart(value: 20, multiplier: .triple)), .bust)
        XCTAssertEqual(engine.sharedScore, 170)
        XCTAssertEqual(engine.currentPlayerIndex, 1)
        XCTAssertTrue(engine.currentTurnDarts.isEmpty)
    }

    func testPractice170CheckoutResetsTo170AndPassesOn() {
        let engine = Practice170Engine(players: players(2))
        engine.throwDart(Dart(value: 20, multiplier: .triple))   // 110
        engine.throwDart(Dart(value: 20, multiplier: .triple))   // 50
        XCTAssertEqual(engine.throwDart(Dart(value: 25, multiplier: .double)), .checkout)
        XCTAssertEqual(engine.roundsFinished(for: 0), 1)
        XCTAssertEqual(engine.sharedScore, 170)
        XCTAssertEqual(engine.currentPlayerIndex, 1)
    }

    func testPractice170FirstDartBustPassesOnRightAway() {
        let engine = Practice170Engine(players: players(2))
        engine.throwDart(Dart(value: 20, multiplier: .triple))   // 110
        engine.throwDart(Dart(value: 20, multiplier: .triple))   // 50
        engine.throwDart(Dart(value: 20, multiplier: .single))   // 30, turn over
        XCTAssertEqual(engine.currentPlayerIndex, 1)
        // Player 2 overshoots 30 with the first dart: back to 30, player 1 again.
        XCTAssertEqual(engine.throwDart(Dart(value: 20, multiplier: .double)), .bust)
        XCTAssertEqual(engine.sharedScore, 30)
        XCTAssertEqual(engine.currentPlayerIndex, 0)
        XCTAssertTrue(engine.currentTurnDarts.isEmpty)
    }

    func testPractice170TypedFinishWithUnlikelyDartCountStillCounts() {
        let engine = Practice170Engine(players: players(1))
        engine.throwDart(Dart(value: 20, multiplier: .triple))   // 110
        engine.throwDart(Dart(value: 20, multiplier: .triple))   // 50
        engine.throwDart(Dart.miss)                              // turn over, still 50
        // 50 in "1 dart" works (bull); ask for 1 and expect a checkout.
        XCTAssertEqual(engine.throwVisit(total: 50, dartsUsed: 1), .checkout)
        XCTAssertEqual(engine.roundsFinished(for: 0), 1)
    }

    // MARK: Killer

    func testKillerSelfKnockoutEndsTheTurn() {
        let engine = KillerEngine(players: players(3), startingLives: 1)
        engine.throwAssignmentDart(Dart(value: 1))
        engine.throwAssignmentDart(Dart(value: 2))
        engine.throwAssignmentDart(Dart(value: 3))
        // Player 0 goes live with a triple, then hits their own number.
        engine.throwDart(Dart(value: 1, multiplier: .triple))
        engine.throwDart(Dart(value: 1, multiplier: .single))
        XCTAssertEqual(engine.lives(for: 0), 0)
        XCTAssertFalse(engine.isGameOver)
        XCTAssertEqual(engine.currentPlayerIndex, 1)
    }

    // MARK: Around the Clock

    func testDoublesCannotSkipTheBull() {
        let engine = AroundClockEngine(players: players(1), finishOnBull: true, multipliersCount: true, reverse: false)
        // Walk to 19 with singles.
        for n in 1...18 { engine.throwDart(Dart(value: n)) }
        XCTAssertEqual(engine.currentTarget(for: 0), 19)
        engine.throwDart(Dart(value: 19, multiplier: .triple))
        XCTAssertFalse(engine.isGameOver)
        XCTAssertEqual(engine.currentTarget(for: 0), 25)
        engine.throwDart(Dart(value: 25))
        XCTAssertTrue(engine.isGameOver)
    }

    func testReverseStillFinishesOnTheBull() {
        let engine = AroundClockEngine(players: players(1), finishOnBull: true, multipliersCount: false, reverse: true)
        XCTAssertEqual(engine.sequence.first, 20)
        XCTAssertEqual(engine.sequence.last, 25)
    }

    // MARK: Draws

    func testCountUpTieIsADraw() {
        let engine = CountUpEngine(players: players(2), totalRounds: 1)
        for _ in 0..<3 { engine.throwDart(Dart(value: 20)) }
        for _ in 0..<3 { engine.throwDart(Dart(value: 20)) }
        XCTAssertTrue(engine.isGameOver)
        XCTAssertNil(engine.winnerIndex)
    }

    func testHalveItClearWinnerStillWins() {
        let engine = HalveItEngine(players: players(2), targets: [.number(20)])
        for _ in 0..<3 { engine.throwDart(Dart(value: 20)) }
        for _ in 0..<3 { engine.throwDart(Dart.miss) }
        XCTAssertTrue(engine.isGameOver)
        XCTAssertEqual(engine.winnerIndex, 0)
    }

    func testHalveItTargetStaysReadableAfterTheLastRound() {
        let engine = HalveItEngine(players: players(1), targets: [.number(20), .number(19)])
        for _ in 0..<6 { engine.throwDart(Dart.miss) }
        XCTAssertTrue(engine.isGameOver)
        XCTAssertEqual(engine.currentTarget, .number(19))   // used to read past the end
    }

    // MARK: Play again

    func testPlayAgainLetsTheNextPlayerStartAndKeepsInputModes() {
        var config = GameLaunchConfig()
        config.players = players(3)
        config.playerInputModes = [.visitTotal, .perDart, .perDart]
        let next = config.rotatedStarter()
        XCTAssertEqual(next.players.map(\.name), ["P2", "P3", "P1"])
        XCTAssertEqual(next.playerInputModes, [.perDart, .perDart, .visitTotal])
    }

    // MARK: Names

    func testNamesAreCleanedAndKeptApart() {
        XCTAssertEqual(PlayerName.resolve(["  Tim ", "tim", "", "Lisa\n"]), ["Tim", "tim 2", "Player 3", "Lisa"])
        XCTAssertTrue(PlayerName.isPlaceholder("Player 4"))
        XCTAssertFalse(PlayerName.isPlaceholder("Player One"))
        XCTAssertEqual(PlayerName.clean(String(repeating: "a", count: 50)).count, PlayerName.maxLength)
    }
}
