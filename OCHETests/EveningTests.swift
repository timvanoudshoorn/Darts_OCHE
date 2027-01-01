import XCTest
import SwiftData
@testable import OCHE

/// The evening ranking.
final class EveningTests: XCTestCase {

    private let players = [GamePlayer(name: "Tim"), GamePlayer(name: "Roan")]
    private let doubleTop = Dart(value: 20, multiplier: .double)

    /// Tim wins one leg of a first-to-two match on 40; it stays open.
    private func openMatch(at date: Date) throws -> SavedMatch {
        let engine = X01Engine(players: players, startingScore: 40, legsToWin: 2)
        engine.throwDart(doubleTop)
        var saved = SavedMatch(id: UUID(), mode: .standard, config: GameLaunchConfig(),
                               state: try JSONEncoder().encode(engine.current))
        saved.eveningAt = date
        return saved
    }

    func testRankingSortsOnLegsAndSkipsGuestsAndTheBot() {
        func hit(_ player: Int) -> DartLogEntry {
            DartLogEntry(playerIndex: player, turnIndex: 0, dart: doubleTop, isCheckoutHit: true)
        }
        func miss(_ player: Int) -> DartLogEntry {
            DartLogEntry(playerIndex: player, turnIndex: 0, dart: .miss)
        }
        let table = Evening.ranking([
            (["Tim", "Roan"], [miss(0), hit(1)]),
            (["roan", "Tim"], [hit(0), miss(1)]),
            (["Tim", "Player 2"], [hit(0), miss(1)]),
            (["Tim", DartBot.name], [miss(0), hit(1)]),
        ])
        XCTAssertEqual(table.map(\.name), ["Roan", "Tim"])
        XCTAssertEqual(table.map(\.legs), [2, 1])
        XCTAssertEqual(table[0].highestCheckout, 40)
        XCTAssertEqual(table[1].darts, 4)
        XCTAssertEqual(table.map(\.legsLost), [0, 3])
        XCTAssertEqual(table[0].bestLegDarts, 1)
        XCTAssertEqual(table[0].checkoutHits, 2)
    }

    func testSoloLegCountsForTheAverageOnly() {
        let log = [DartLogEntry(playerIndex: 0, turnIndex: 0, dart: doubleTop, isCheckoutHit: true)]
        let table = Evening.ranking([(["Tim"], log)])
        XCTAssertEqual(table.first?.legs, 0)
        XCTAssertEqual(table.first?.average, 120)
    }

    func testFinishedLegsOfTheOpenMatchCountOnlyDuringTheEvening() throws {
        let start = Date()
        let evening = Evening(start: start)
        let now = try openMatch(at: start.addingTimeInterval(60))
        XCTAssertEqual(evening.standings(records: [], unfinished: now).first?.legs, 1)
        let before = try openMatch(at: start.addingTimeInterval(-60))
        XCTAssertTrue(evening.standings(records: [], unfinished: before).isEmpty)
    }

    func testThrowingTheOpenMatchAwayKeepsItsLegsOnce() throws {
        let container = try ModelContainer(for: PlayerProfile.self, MatchRecord.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container)
        let start = Date().addingTimeInterval(-60)

        Evening.keepLegs(of: try openMatch(at: Date()), in: context)

        let records = try context.fetch(FetchDescriptor<MatchRecord>())
        XCTAssertEqual(records.count, 1)
        XCTAssertNil(records.first?.winnerIndex)
        let tim = try XCTUnwrap(context.fetch(FetchDescriptor<PlayerProfile>()).first { $0.name == "Tim" })
        XCTAssertEqual(tim.totalDartsThrown, 1)
        XCTAssertEqual(tim.totalMatchesWon, 0)
        XCTAssertEqual(Evening(start: start).standings(records: records, unfinished: nil).first?.legs, 1)
    }

    func testMatchesSavedByOlderBuildsStillLoad() throws {
        var saved = try openMatch(at: Date())
        saved.eveningAt = nil
        let data = try JSONEncoder().encode(saved)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("eveningAt"))
        XCTAssertNil(try JSONDecoder().decode(SavedMatch.self, from: data).eveningAt)
    }
}

/// Awards and the history of finished sessions.
final class PastSessionTests: XCTestCase {

    private func miss(_ player: Int, turn: Int = 0) -> DartLogEntry {
        DartLogEntry(playerIndex: player, turnIndex: turn, dart: .miss)
    }

    private func doubleOne(_ player: Int) -> DartLogEntry {
        DartLogEntry(playerIndex: player, turnIndex: 1, dart: Dart(value: 1, multiplier: .double), isCheckoutHit: true)
    }

    func testAwardsGoToOnePlayerOverAllMatches() {
        let awards = SessionAward.awards(for: [
            (["Tim", "Sam"], [miss(1), miss(1), doubleOne(0)]),
            (["Sam", "Tim"], [miss(0)]),
        ])
        XCTAssertEqual(awards.first { $0.title == "Wall Painter" }?.player, "Sam")
        XCTAssertEqual(awards.first { $0.title == "Madhouse" }?.player, "Tim")
        XCTAssertTrue(SessionAward.awards(for: [(["Tim"], [miss(0), miss(0), miss(0)])]).isEmpty)
    }

    func testFinishedSessionsAreKeptOnceAndCounted() {
        let before = PastSession.load()
        defer {
            PastSession.clearAll()
            before.forEach(PastSession.add)
        }
        PastSession.clearAll()
        let session = PastSession(start: Date(), end: Date(),
                                  standings: [EveningStanding(name: "Tim", legs: 2)], awards: [])
        PastSession.add(session)
        PastSession.add(session)
        XCTAssertEqual(PastSession.load(), [session])
        XCTAssertEqual(PastSession.wins(in: PastSession.load()).map(\.count), [1])
        PastSession.remove(session.id)
        XCTAssertTrue(PastSession.load().isEmpty)
    }
}
