import XCTest
@testable import OCHE

final class StartMethodTests: XCTestCase {

    func testCoinTossNeedsExactlyTwoPlayers() {
        XCTAssertTrue(StartMethod.options(mode: .standard, players: 2, hasBot: false).contains(.coinToss))
        XCTAssertFalse(StartMethod.options(mode: .standard, players: 3, hasBot: false).contains(.coinToss))
    }

    func testNoBullOffAgainstTheComputer() {
        XCTAssertEqual(StartMethod.resolve(.bullOff, mode: .standard, players: 2, hasBot: true), .random)
    }

    func testNothingToDecideAloneOrInTheDrill() {
        XCTAssertTrue(StartMethod.options(mode: .standard, players: 1, hasBot: false).isEmpty)
        XCTAssertTrue(StartMethod.options(mode: .practice170, players: 3, hasBot: false).isEmpty)
    }

    func testReorderingKeepsEachPlayersScoringInput() {
        var config = GameLaunchConfig()
        config.seat(["A", "B"], inputModes: [.perDart, .visitTotal])
        config.reorder([1, 0])
        XCTAssertEqual(config.players.map(\.name), ["B", "A"])
        XCTAssertEqual(config.inputMode(forPlayer: 0), .visitTotal)
    }
}
