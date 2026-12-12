import XCTest
@testable import OCHE

final class RivalryTests: XCTestCase {

    private func result(_ day: Double, _ winner: String, _ players: [String] = ["Tim", "Roan"]) -> Rivalry.Result {
        Rivalry.Result(date: Date(timeIntervalSince1970: day * 86_400), players: players, winner: winner)
    }

    func testCountsWinsAndTheCurrentStreak() {
        let rivalry = Rivalry.between("Tim", "Roan", results: [
            result(1, "Roan"), result(2, "Tim"), result(3, "Tim"),
        ])
        XCTAssertEqual(rivalry.winsA, 2)
        XCTAssertEqual(rivalry.winsB, 1)
        XCTAssertEqual(rivalry.streakHolder, "Tim")
        XCTAssertEqual(rivalry.streak, 2)
    }

    func testOnlyDuelsBetweenTheseTwoCount() {
        let rivalry = Rivalry.between("Tim", "Roan", results: [
            result(1, "Tim", ["Tim", "Roan", "Sam"]),
            result(2, "Tim", ["Tim", "Sam"]),
        ])
        XCTAssertEqual(rivalry.played, 0)
    }
}

final class MatchAwardTests: XCTestCase {

    private func entry(_ player: Int, _ turn: Int, _ value: Int, _ multiplier: Multiplier = .single) -> DartLogEntry {
        DartLogEntry(playerIndex: player, turnIndex: turn, dart: Dart(value: value, multiplier: multiplier))
    }

    func testA180EarnsTheMaximumAward() {
        let log = (0..<3).map { _ in entry(1, 0, 20, .triple) }
        let first = MatchAward.awards(for: log, playerCount: 2).first
        XCTAssertEqual(first?.title, "Maximum")
        XCTAssertEqual(first?.playerIndex, 1)
    }

    func testNoAwardsWhenPlayingAlone() {
        let log = (0..<3).map { _ in entry(0, 0, 20, .triple) }
        XCTAssertTrue(MatchAward.awards(for: log, playerCount: 1).isEmpty)
    }
}
