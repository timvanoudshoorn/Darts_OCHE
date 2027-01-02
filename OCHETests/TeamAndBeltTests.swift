import XCTest
@testable import OCHE

/// Matches in two teams, and who holds the belt.
final class TeamAndBeltTests: XCTestCase {

    private let players = [
        GamePlayer(name: "Tim", team: 0), GamePlayer(name: "Roan", team: 1),
        GamePlayer(name: "Sam", team: 0), GamePlayer(name: "Kim", team: 1),
    ]
    private let treble = Dart(value: 20, multiplier: .triple)
    private let doubleTop = Dart(value: 20, multiplier: .double)

    func testPartnersShareOneScore() {
        let engine = X01Engine(players: players, startingScore: 501)
        engine.throwDart(treble)
        XCTAssertEqual(engine.scores, [441, 501, 441, 501])
    }

    func testAFinishedLegCountsForBothPartners() {
        let engine = X01Engine(players: players, startingScore: 40)
        XCTAssertEqual(engine.throwDart(doubleTop), .checkout)
        XCTAssertEqual(engine.legsWon, [1, 0, 1, 0])
        XCTAssertEqual(engine.dartLog.winningSeats(winner: engine.winnerIndex), [0, 2])
        XCTAssertNil(MatchStatistics.compute(from: engine.dartLog, playerIndex: 0).bestLegDarts)

        let table = Evening.ranking([(players.map(\.name), engine.dartLog)])
        XCTAssertEqual(table.filter { $0.legs == 1 }.map(\.name).sorted(), ["Sam", "Tim"])
    }

    func testSeatsAlternateWhoeverStarts() {
        var config = GameLaunchConfig()
        config.teamPlay = true
        config.seat(["Tim", "Roan", "Sam", "Kim"], inputModes: [.perDart, .perDart, .perDart, .perDart])
        XCTAssertEqual(config.players.map(\.team), [0, 1, 0, 1])
        config.reorder([1, 3, 0, 2])   // as a bull-off might leave it
        XCTAssertEqual(config.alternatingTeams().players.map(\.name), ["Roan", "Tim", "Kim", "Sam"])
    }

    func testNoTeamsWithThreePlayers() {
        var config = GameLaunchConfig()
        config.teamPlay = true
        config.seat(["Tim", "Roan", "Sam"], inputModes: [.perDart, .perDart, .perDart])
        XCTAssertEqual(config.players.compactMap(\.team), [])
    }

    func testTheBeltStaysUntilSomeoneElseWins() {
        func session(_ name: String, legs: Int, day: Double) -> PastSession {
            PastSession(start: Date(timeIntervalSince1970: day * 86_400), end: Date(),
                        standings: [EveningStanding(name: name, legs: legs)], awards: [])
        }
        let sessions = [session("Tim", legs: 2, day: 1), session("Roan", legs: 3, day: 2),
                        session("Roan", legs: 1, day: 3), session("Sam", legs: 0, day: 4)]
        XCTAssertEqual(PastSession.champion(in: sessions)?.name, "Roan")
        XCTAssertEqual(PastSession.champion(in: sessions)?.defences, 1)
    }
}
