import XCTest
@testable import OCHE

final class SavedMatchTests: XCTestCase {

    override func tearDown() {
        SavedMatch.clear()
        super.tearDown()
    }

    func testASavedMatchContinuesWhereItStopped() throws {
        let players = [GamePlayer(name: "A"), GamePlayer(name: "B")]
        let engine = X01Engine(players: players, startingScore: 501)
        engine.throwDart(Dart(value: 20, multiplier: .triple))

        let id = UUID()
        SavedMatch.save(SavedMatch(
            id: id,
            mode: .standard,
            config: GameLaunchConfig(),
            state: try JSONEncoder().encode(engine.current)
        ))

        let resumed = X01Engine(players: players, startingScore: 501).resume(id)
        XCTAssertEqual(resumed.remaining(for: 0), 441)
        XCTAssertEqual(resumed.currentTurnDarts.count, 1)
    }

    func testANewMatchDoesNotPickUpTheSavedOne() {
        let engine = X01Engine(players: [GamePlayer(name: "A")], startingScore: 301).resume(nil)
        XCTAssertEqual(engine.remaining(for: 0), 301)
    }
}
