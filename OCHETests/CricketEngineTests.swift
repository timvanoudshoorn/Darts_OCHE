import XCTest
@testable import OCHE

final class CricketEngineTests: XCTestCase {
    private func players() -> [GamePlayer] {
        [GamePlayer(name: "A"), GamePlayer(name: "B")]
    }

    func testStandardScoresForThrower() {
        let engine = CricketEngine(players: players())
        engine.throwDart(Dart(value: 20, multiplier: .triple)) // closes 20
        engine.throwDart(Dart(value: 20, multiplier: .triple)) // 60 extra points
        XCTAssertEqual(engine.scores[0], 60)
        XCTAssertEqual(engine.scores[1], 0)
    }

    func testCutThroatGivesPointsToOpponent() {
        let engine = CricketEngine(players: players(), cutThroat: true)
        engine.throwDart(Dart(value: 20, multiplier: .triple))
        engine.throwDart(Dart(value: 20, multiplier: .triple))
        XCTAssertEqual(engine.scores[0], 0)
        XCTAssertEqual(engine.scores[1], 60)
    }
}
