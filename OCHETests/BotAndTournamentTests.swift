import XCTest
@testable import OCHE

final class DartBotTests: XCTestCase {

    func testHitsWhatItAimsAtWhenItDoesNotScatter() {
        let targets = [
            Dart(value: 20, multiplier: .triple),
            Dart(value: 16, multiplier: .double),
            Dart(value: 3, multiplier: .single),
            Dart(value: 25, multiplier: .double),
            Dart(value: 25, multiplier: .single),
        ]
        for target in targets {
            let spot = DartBot.point(of: target)
            let landed = DartBot.dart(atX: spot.x, y: spot.y)
            XCTAssertEqual(landed.value, target.value)
            XCTAssertEqual(landed.multiplier, target.multiplier)
        }
    }

    func testOutsideTheDoubleRingScoresNothing() {
        XCTAssertEqual(DartBot.dart(atX: 0, y: 200).points, 0)
    }

    func testAimsAtAFinishWhenThereIsOne() {
        XCTAssertEqual(DartBot.target(remaining: 40, dartsLeft: 1).label, "D20")
        XCTAssertEqual(DartBot.target(remaining: 501, dartsLeft: 3).label, "T20")
        XCTAssertEqual(DartBot.target(remaining: 170, dartsLeft: 3).label, "T20")
        XCTAssertEqual(DartBot.target(remaining: 33, dartsLeft: 3).label, "S1")
    }
}

final class TournamentTests: XCTestCase {

    private func names(_ count: Int) -> [String] { (1...count).map { "P\($0)" } }

    func testEveryTournamentSizeEndsWithOneChampion() {
        for count in Tournament.playerRange {
            var tournament = Tournament(players: names(count), startingScore: 501, legs: 1)
            var played = 0
            while let id = tournament.nextMatchID, let match = tournament.match(id) {
                tournament.report(id, winner: match.a!)
                played += 1
            }
            XCTAssertNotNil(tournament.champion, "\(count) players")
            // Knockout: everyone but the champion loses exactly once.
            XCTAssertEqual(played, count - 1, "\(count) players")
        }
    }

    func testAWinnerWhoDidNotPlayIsIgnored() {
        var tournament = Tournament(players: names(4), startingScore: 501, legs: 1)
        tournament.report(0, winner: "Nobody")
        XCTAssertEqual(tournament.nextMatchID, 0)
    }
}
