import XCTest
@testable import OCHE

final class CheckoutTableTests: XCTestCase {

    func testClassicTonPlusFinishes() {
        XCTAssertEqual(CheckoutTable.suggestion(for: 170)?.labels, ["T20", "T20", "D Bull"])
        XCTAssertEqual(CheckoutTable.suggestion(for: 167)?.labels, ["T20", "T19", "D Bull"])
        XCTAssertEqual(CheckoutTable.suggestion(for: 164)?.labels, ["T20", "T18", "D Bull"])
        XCTAssertEqual(CheckoutTable.suggestion(for: 161)?.labels, ["T20", "T17", "D Bull"])
        XCTAssertEqual(CheckoutTable.suggestion(for: 158)?.labels, ["T20", "T20", "D19"])
        XCTAssertEqual(CheckoutTable.suggestion(for: 100)?.labels, ["T20", "D20"])
    }

    func testOneDartFinishes() {
        // With three darts 50 is taken out via 32, the bull shown beside it.
        XCTAssertEqual(CheckoutTable.suggestion(for: 50)?.labels, ["S18", "D16"])
        XCTAssertEqual(CheckoutTable.routes(for: 50).map(\.labels), [["S18", "D16"], ["D Bull"]])
        XCTAssertEqual(CheckoutTable.routes(for: 50, dartsLeft: 1).first?.labels, ["D Bull"])
        XCTAssertEqual(CheckoutTable.suggestion(for: 40)?.labels, ["D20"])
        XCTAssertEqual(CheckoutTable.suggestion(for: 32)?.labels, ["D16"])
        XCTAssertEqual(CheckoutTable.suggestion(for: 2)?.labels, ["D1"])
    }

    func testTwoAndThreeDartFinishes() {
        XCTAssertEqual(CheckoutTable.suggestion(for: 3)?.labels, ["S1", "D1"])
        XCTAssertEqual(CheckoutTable.suggestion(for: 36)?.labels, ["D18"])
        XCTAssertEqual(CheckoutTable.suggestion(for: 60)?.labels, ["S20", "D20"])
    }

    func testRoutesChangeWithTheDartsInHand() {
        XCTAssertEqual(CheckoutTable.routes(for: 82, dartsLeft: 3).map(\.labels), [["T14", "D20"], ["D Bull", "D16"]])
        XCTAssertEqual(CheckoutTable.routes(for: 82, dartsLeft: 2).first?.labels, ["T14", "D20"])
        XCTAssertEqual(CheckoutTable.routes(for: 104, dartsLeft: 2).first?.labels, ["T18", "D Bull"])
    }

    func testStrongPlayersGoViaTheBullFirst() {
        XCTAssertEqual(CheckoutTable.routes(for: 82, strong: true).map(\.labels), [["D Bull", "D16"], ["T14", "D20"]])
    }

    func testStandardRoutesNeverSetUpOnTheBull() {
        for remaining in 2...170 {
            guard let labels = CheckoutTable.suggestion(for: remaining)?.labels else { continue }
            XCTAssertFalse(labels.dropLast().contains { $0.hasSuffix("Bull") }, "\(remaining): \(labels)")
        }
    }

    func testSetupLeavesAGoodNumber() {
        XCTAssertEqual(CheckoutTable.setup(for: 60, dartsLeft: 1), CheckoutTable.Setup(label: "S20", leaves: 40))
        XCTAssertNil(CheckoutTable.setup(for: 40, dartsLeft: 1))
        // Wherever there is no finish there is advice, and it never busts.
        for remaining in 3...170 {
            for darts in 1...2 where CheckoutTable.routes(for: remaining, dartsLeft: darts).isEmpty {
                let setup = CheckoutTable.setup(for: remaining, dartsLeft: darts)
                XCTAssertNotNil(setup, "\(remaining) with \(darts)")
                XCTAssertGreaterThan(setup?.leaves ?? 0, 1)
            }
        }
    }

    func testEveryTwoDartRouteAddsUp() {
        let values = makeDartPointMap()
        for remaining in 2...170 {
            guard let route = CheckoutTable.routes(for: remaining, dartsLeft: 2).first else { continue }
            XCTAssertTrue(route.dartCount <= 2)
            XCTAssertEqual(route.labels.reduce(0) { $0 + (values[$1] ?? 0) }, remaining, "\(remaining)")
        }
    }

    func testBogeyNumbersHaveNoFinish() {
        for bogey in [159, 162, 163, 165, 166, 168, 169] {
            XCTAssertNil(CheckoutTable.suggestion(for: bogey), "\(bogey) should have no double-out finish")
        }
    }

    func testImpossibleScoresHaveNoFinish() {
        XCTAssertNil(CheckoutTable.suggestion(for: 1))
        XCTAssertNil(CheckoutTable.suggestion(for: 0))
        XCTAssertNil(CheckoutTable.suggestion(for: 171))
    }

    func testEverySuggestionEndsInAValidDoubleAndSumsCorrectly() {
        let dartValues: [String: Int] = makeDartPointMap()

        for remaining in 2...170 {
            guard let suggestion = CheckoutTable.suggestion(for: remaining) else { continue }
            XCTAssertTrue(suggestion.labels.count <= 3, "\(remaining) used more than 3 darts")

            let last = suggestion.labels.last!
            XCTAssertTrue(last == "D Bull" || last.hasPrefix("D"), "\(remaining) must finish on a double, got \(last)")

            let total = suggestion.labels.reduce(0) { $0 + (dartValues[$1] ?? 0) }
            XCTAssertEqual(total, remaining, "\(remaining): \(suggestion.labels) sums to \(total)")
        }
    }

    func testSuggestionsReturnsSingleRouteWhenOnlyOneExists() {
        // 170 has exactly one 3-dart double-out route.
        let multi = CheckoutTable.suggestions(for: 170)
        XCTAssertEqual(multi.count, 1)
        XCTAssertEqual(multi.first, CheckoutTable.suggestion(for: 170))
    }

    func testSuggestionsCapsAtLimitWithDistinctSameDartCountRoutes() {
        let dartValues = makeDartPointMap()
        let multi = CheckoutTable.suggestions(for: 80, limit: 3)

        XCTAssertEqual(multi.count, 3, "80 has several valid 2-dart routes, expected the cap to apply")
        XCTAssertEqual(Set(multi).count, multi.count, "all returned routes should be distinct")

        for route in multi {
            XCTAssertEqual(route.dartCount, 2, "all alternatives for 80 should use the same minimal dart count")
            let last = route.labels.last!
            XCTAssertTrue(last == "D Bull" || last.hasPrefix("D"), "route must finish on a double")
            let total = route.labels.reduce(0) { $0 + (dartValues[$1] ?? 0) }
            XCTAssertEqual(total, 80, "\(route.labels) should sum to 80")
        }
    }

    func testSuggestionsFirstAlwaysMatchesSingleSuggestion() {
        for remaining in 2...170 {
            let single = CheckoutTable.suggestion(for: remaining)
            let multi = CheckoutTable.suggestions(for: remaining)
            XCTAssertEqual(multi.first, single, "suggestions(for:)'s first result must match suggestion(for:) for \(remaining)")
        }
    }

    func testSuggestionsEmptyWhereSuggestionIsNil() {
        for bogey in [159, 162, 163, 165, 166, 168, 169] {
            XCTAssertTrue(CheckoutTable.suggestions(for: bogey).isEmpty)
        }
        XCTAssertTrue(CheckoutTable.suggestions(for: 1).isEmpty)
        XCTAssertTrue(CheckoutTable.suggestions(for: 171).isEmpty)
    }

    private func makeDartPointMap() -> [String: Int] {
        var map: [String: Int] = ["D Bull": 50, "Bull": 25]
        for n in 1...20 {
            map["S\(n)"] = n
            map["D\(n)"] = n * 2
            map["T\(n)"] = n * 3
        }
        return map
    }
}
